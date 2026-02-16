"""
Views for teacher app - API layer for App 3
"""
from rest_framework import viewsets, status, filters
from rest_framework.decorators import action, api_view, permission_classes
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated, AllowAny
from django_filters.rest_framework import DjangoFilterBackend
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from management_admin.models import Examination_management
try:
    import pandas as pd
except ImportError:
    # Fallback for Python 3.14/Pandas 3.0 dev environment issues
    import logging
    logging.getLogger(__name__).warning("Pandas could not be imported. Excel features will be disabled.")
    pd = None
import openpyxl
from io import BytesIO
from rest_framework.views import APIView
from rest_framework.parsers import MultiPartParser

# Combine models: Standard ones + Projects/Tasks from gudisa
from .models import (
    Class, ClassStudent, Attendance, Assignment,
    Exam, Grade, Timetable, StudyMaterial, Project, StudentProject, Task, Homework
)

# Combine serializers: ClassList from HEAD + Project serializers from gudisa
from .serializers import (
    ClassSerializer, ClassListSerializer, ClassStudentSerializer, AttendanceSerializer,
    AssignmentSerializer, ExamSerializer, GradeSerializer,
    TimetableSerializer, StudyMaterialSerializer,
    ProjectSerializer, StudentProjectSerializer, TaskSerializer, HomeworkSerializer
)

from main_login.permissions import IsTeacher, IsAdminOrTeacher
from main_login.mixins import SchoolFilterMixin
from management_admin.models import Teacher, Student
from management_admin.serializers import TeacherSerializer, StudentSerializer
from student_parent.models import Communication
from student_parent.serializers import CommunicationSerializer
from django.db.models import Q, Avg, Count
from datetime import timedelta


class ClassViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Class management"""
    queryset = Class.objects.all()
    serializer_class = ClassSerializer
    permission_classes = [IsAuthenticated, IsAdminOrTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['teacher', 'department', 'academic_year']
    search_fields = ['name', 'section']
    ordering_fields = ['name', 'created_at']
    ordering = ['-created_at']
    pagination_class = None # Show all classes for dropdowns

    
    def get_queryset(self):
        """Filter classes by current teacher (and by name/section when provided for project form lookup)."""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            if teacher.school_id:
                qs = Class.objects.filter(school_id=teacher.school_id)
            else:
                qs = Class.objects.filter(teacher=teacher)
            name = (self.request.query_params.get('name') or '').strip()
            section = (self.request.query_params.get('section') or '').strip()
            if name:
                qs = qs.filter(name__iexact=name)
            if section:
                qs = qs.filter(section__iexact=section)
            return qs.order_by('name', 'section')
        except Teacher.DoesNotExist:
            return Class.objects.none()


class ClassStudentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for ClassStudent management"""
    queryset = ClassStudent.objects.all()
    serializer_class = ClassStudentSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter]
    filterset_fields = ['class_obj', 'student']

    @action(detail=False, methods=['get'])
    def search(self, request):
        print(f"DEBUG_SEARCH: Called with params {request.query_params}")
        """
        Search for students by class name and section string.
        Optionally returns marks for a specific subject/exam.
        """
        class_name = request.query_params.get('class_name', '').strip()
        section = request.query_params.get('section', '').strip()
        subject = request.query_params.get('subject', '').strip()
        exam_type = request.query_params.get('exam_type', '').strip()
        exam_date = request.query_params.get('exam_date', '').strip()
        exam_id = request.query_params.get('exam_id', '').strip()
        
        print(f"DEBUG_SEARCH: class_name={class_name}, section={section}, exam_id={exam_id}")
        
        if not class_name:
            return Response({'error': 'class_name is required'}, status=status.HTTP_400_BAD_REQUEST)
            
        school_id = self.get_school_id()
        if not school_id:
             try:
                 teacher = Teacher.objects.get(user=request.user)
                 school_id = teacher.school_id
             except Teacher.DoesNotExist:
                 pass

        # Find matching student records
        student_query = Q(applying_class__iexact=class_name)
        if "Class " in class_name:
             short_name = class_name.replace("Class ", "").strip()
             student_query |= Q(applying_class__iexact=short_name)
        elif class_name.isdigit():
             full_name = f"Class {class_name}"
             student_query |= Q(applying_class__iexact=full_name)

        students = Student.objects.filter(student_query)
        if section:
            students = students.filter(Q(section__iexact=section) | Q(section__iexact=f"Section {section}"))
        if school_id:
            students = students.filter(school_id=school_id)
        
        print(f"DEBUG_RESULTS: Final student count={students.count()}")

        # Find matching classes for Exam lookup
        class_query = Q(name__iexact=class_name)
        if "Class " in class_name:
             short_name = class_name.replace("Class ", "").strip()
             class_query |= Q(name__iexact=short_name)
        elif class_name.isdigit():
             full_name = f"Class {class_name}"
             class_query |= Q(name__iexact=full_name)
        
        target_classes = Class.objects.filter(class_query)
        if section:
            target_classes = target_classes.filter(section__iexact=section)
        if school_id:
            target_classes = target_classes.filter(school_id=school_id)
        
        print(f"DEBUG_RESULTS: Matching classes for exams count={target_classes.count()} IDs={[c.id for c in target_classes]}")

        # Fetch Marks
        marks_map = {}
        if exam_id or exam_type:
            try:
                if exam_id:
                    exam = Exam.objects.filter(id=exam_id).first()
                    print(f"DEBUG_RESULTS: Fetching for specific exam_id={exam_id}, found={exam is not None}")
                    if exam:
                        grades_qs = Grade.objects.filter(exam=exam)
                        for g in grades_qs:
                            marks_map[g.student_id] = float(g.marks_obtained)
                elif subject and exam_date:
                    # Specific Subject/Date search (Results Tab)
                    print(f"DEBUG_RESULTS: Fetching marks for subject={subject}, type={exam_type}, date={exam_date}")
                    exam = Exam.objects.filter(
                        class_obj__in=target_classes,
                        subject__iexact=subject,
                        exam_type__iexact=exam_type,
                        exam_date__date=exam_date
                    ).first()
                    if exam:
                        print(f"DEBUG_RESULTS: Found exam ID={exam.id}")
                        grades_qs = Grade.objects.filter(exam=exam)
                        for g in grades_qs:
                            marks_map[g.student_id] = float(g.marks_obtained)
                    else:
                        print(f"DEBUG_RESULTS: No specific exam found")
                elif exam_type:
                    # Aggregated search for all subjects of this exam type (Grades Tab)
                    print(f"DEBUG_RESULTS: Performing aggregated search for type={exam_type}")
                    
                    # Fuzzy match exam type (handle 'Midterm' vs 'Midterm Exam')
                    exam_type_query = Q(exam_type__iexact=exam_type)
                    if " Exam" in exam_type:
                        base_type = exam_type.replace(" Exam", "").strip()
                        exam_type_query |= Q(exam_type__iexact=base_type)
                    elif " exam" in exam_type:
                        base_type = exam_type.replace(" exam", "").strip()
                        exam_type_query |= Q(exam_type__iexact=base_type)
                    else:
                        exam_type_query |= Q(exam_type__iexact=f"{exam_type} Exam")
                        exam_type_query |= Q(exam_type__iexact=f"{exam_type} exam")

                    exams = Exam.objects.filter(
                        exam_type_query,
                        class_obj__in=target_classes
                    )
                    print(f"DEBUG_RESULTS: Found {exams.count()} exams for aggregation")
                    
                    avg_marks = Grade.objects.filter(exam__in=exams).values('student_id').annotate(avg_score=Avg('marks_obtained'))
                    print(f"DEBUG_RESULTS: Aggregated grades for {avg_marks.count()} students")
                    for entry in avg_marks:
                        marks_map[entry['student_id']] = float(entry['avg_score'])
            except Exception as e:
                print(f"DEBUG_RESULTS: Error fetching marks for search: {e}")

        # Format for frontend compatibility
        data = []
        for s in students:
            data.append({
                'id': s.pk,
                'student': StudentSerializer(s).data,
                'marks': marks_map.get(s.pk, -1.0) # -1 means no marks entered yet
            })
        print(f"DEBUG_RESULTS: Returning {len(data)} results")
        return Response(data)

    @action(detail=False, methods=['get'], url_path='class_summary')
    def class_summary(self, request):
        """
        For a given class (class_obj id) or teacher's assigned class (use_my_class=1),
        return total students, class average attendance, and per-student attendance (monthly, half-yearly, yearly).
        """
        from django.utils import timezone as tz
        school_id = self.get_school_id()
        use_my_class = request.query_params.get('use_my_class', '').lower() in ('1', 'true', 'yes')
        cls = None
        if use_my_class:
            try:
                teacher = Teacher.objects.get(user=request.user)
                tc = (teacher.class_teacher_class or '').strip()
                ts = (teacher.class_teacher_section or '').strip()
                if tc or ts:
                    sid = school_id or getattr(teacher, 'school_id', None)
                    q = Class.objects.filter(school_id=sid) if sid else Class.objects.all()
                    if tc:
                        short = tc.replace('Class ', '').strip()
                        q = q.filter(
                            Q(name__iexact=tc) |
                            Q(name__iexact=f'Class {tc}') |
                            Q(name__iexact=short) |
                            Q(name__iexact=f'Class {short}')
                        )
                    if ts:
                        q = q.filter(Q(section__iexact=ts) | Q(section__iexact=f'Section {ts}'))
                    cls = q.first()
            except Teacher.DoesNotExist:
                pass
        if cls is None:
            class_obj_id = request.query_params.get('class_obj')
            if not class_obj_id:
                return Response({'error': 'class_obj is required, or use_my_class=1 for assigned class'}, status=status.HTTP_400_BAD_REQUEST)
            try:
                cls = Class.objects.get(pk=class_obj_id)
            except Class.DoesNotExist:
                return Response({'error': 'Class not found'}, status=status.HTTP_404_NOT_FOUND)
        if school_id and cls.school_id != school_id:
            return Response({'error': 'Class not in your school'}, status=status.HTTP_403_FORBIDDEN)
        today = tz.now().date()
        month_start = today - timedelta(days=30)
        half_start = today - timedelta(days=180)
        year_start = today - timedelta(days=365)
        # Students in this class: first try ClassStudent; if none, fallback to Student.applying_class + section (same as attendance)
        class_students = ClassStudent.objects.filter(class_obj=cls).select_related('student')
        student_ids = [cs.student_id for cs in class_students]
        students = Student.objects.filter(pk__in=student_ids) if student_ids else Student.objects.none()
        if students.count() == 0:
            class_name = cls.name or ''
            section = cls.section or ''
            student_query = Q(applying_class__iexact=class_name)
            if 'Class ' in class_name:
                short_name = class_name.replace('Class ', '').strip()
                student_query |= Q(applying_class__iexact=short_name)
            elif class_name.isdigit():
                student_query |= Q(applying_class__iexact=f'Class {class_name}')
            students = Student.objects.filter(student_query)
            if section:
                students = students.filter(
                    Q(section__iexact=section) | Q(section__iexact=f'Section {section}')
                )
            # Student has ForeignKey(school); filter by related School.school_id (string)
            if school_id:
                students = students.filter(school__school_id=school_id)
        total_students = students.count()
        if total_students == 0:
            return Response({
                'total_students': 0,
                'class_average_attendance': 0.0,
                'class_name': getattr(cls, 'name', None) or '',
                'section': getattr(cls, 'section', None) or '',
                'students': [],
            })
        # Attendance for this class in the three periods
        att_month = Attendance.objects.filter(class_obj=cls, date__gte=month_start, date__lte=today)
        att_half = Attendance.objects.filter(class_obj=cls, date__gte=half_start, date__lte=today)
        att_year = Attendance.objects.filter(class_obj=cls, date__gte=year_start, date__lte=today)
        def pct(present_count, total_count):
            if total_count == 0:
                return 0.0
            return round(100.0 * present_count / total_count, 1)
        students_data = []
        total_present_month = 0
        total_count_month = 0
        total_present_half = 0
        total_count_half = 0
        total_present_year = 0
        total_count_year = 0
        for student in students:
            s_month = att_month.filter(student=student)
            s_half = att_half.filter(student=student)
            s_year = att_year.filter(student=student)
            c_month = s_month.count()
            c_half = s_half.count()
            c_year = s_year.count()
            p_month = s_month.filter(status='present').count()
            p_half = s_half.filter(status='present').count()
            p_year = s_year.filter(status='present').count()
            # Optional: count 'late' as present for attendance %
            p_month += s_month.filter(status='late').count()
            p_half += s_half.filter(status='late').count()
            p_year += s_year.filter(status='late').count()
            total_present_month += p_month
            total_count_month += c_month
            total_present_half += p_half
            total_count_half += c_half
            total_present_year += p_year
            total_count_year += c_year
            students_data.append({
                'id': student.pk,
                'student_id': getattr(student, 'student_id', None) or student.admission_number or str(student.pk),
                'name': student.student_name,
                'attendance_monthly_pct': pct(p_month, c_month),
                'attendance_half_yearly_pct': pct(p_half, c_half),
                'attendance_yearly_pct': pct(p_year, c_year),
            })
        class_avg_month = pct(total_present_month, total_count_month) if total_count_month else 0.0
        class_avg_half = pct(total_present_half, total_count_half) if total_count_half else 0.0
        class_avg_year = pct(total_present_year, total_count_year) if total_count_year else 0.0
        class_average_attendance = round((class_avg_month + class_avg_half + class_avg_year) / 3.0, 1)
        if (total_count_month + total_count_half + total_count_year) == 0:
            class_average_attendance = 0.0
        return Response({
            'total_students': total_students,
            'class_average_attendance': class_average_attendance,
            'class_name': getattr(cls, 'name', None) or '',
            'section': getattr(cls, 'section', None) or '',
            'students': students_data,
        })

    def get_queryset(self):
        # Force reload
        """Filter class students by teacher's school"""
        queryset = super().get_queryset()
        
        # Get school_id for current teacher
        school_id = self.get_school_id()
        
        if school_id:
            # Filter by school_id (ClassStudent has school_id field)
            queryset = queryset.filter(school_id=school_id)
        else:
            # If no school_id, try to filter by teacher's classes
            try:
                teacher = Teacher.objects.get(user=self.request.user)
                if teacher:
                    # Get classes for this teacher and filter students in those classes
                    class_ids = Class.objects.filter(teacher=teacher).values_list('id', flat=True)
                    queryset = queryset.filter(class_obj_id__in=class_ids)
            except Teacher.DoesNotExist:
                queryset = queryset.none()
        
        return queryset


class AttendanceViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Attendance management"""
    queryset = Attendance.objects.all()
    serializer_class = AttendanceSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'student', 'date', 'status']
    ordering_fields = ['date', 'created_at']
    ordering = ['-date']

    @action(detail=False, methods=['get'])
    def get_students_for_attendance(self, request):
        """
        Get students for a specific class and section for attendance marking.
        Query params: class_name, section, date (optional)
        """
        class_name = request.query_params.get('class_name', '').strip()
        section = request.query_params.get('section', '').strip()
        date_str = request.query_params.get('date')
        
        # 1. Get Teacher Profile (any teacher can mark attendance for any class/section in their school)
        user = request.user
        teacher = Teacher.objects.filter(user=user).first()
        if not teacher:
            return Response({'error': 'Teacher profile not found'}, status=status.HTTP_404_NOT_FOUND)

        # 2. Require class and section
        if not class_name or not section:
            return Response(
                {'error': 'class_name and section are required'},
                status=status.HTTP_400_BAD_REQUEST
            )
            
        try:
            # Find or create the class
            # Find or create the class
            # Modified to handle MultipleObjectsReturned by being more specific and using filter()
            current_academic_year = '2025-2026'
            
            # Search for existing class with school context
            classes_query = Class.objects.filter(
                name=class_name,
                section=section
            )
            
            # Filter by school to avoid cross-school conflicts
            if teacher.school_id:
                classes_query = classes_query.filter(school_id=teacher.school_id)
            
            # Filter by academic year
            classes_query = classes_query.filter(academic_year=current_academic_year)
            
            if classes_query.exists():
                # If multiple found (e.g. data consistency issue), confidently pick the first one
                class_obj = classes_query.first()
                if classes_query.count() > 1:
                    print(f"DEBUG_ATTENDANCE: Warning - Found {classes_query.count()} classes for {class_name} {section} {current_academic_year}. Using first ID: {class_obj.id}")
            else:
                # Create if not found
                class_obj = Class.objects.create(
                    name=class_name,
                    section=section,
                    teacher=teacher,
                    academic_year=current_academic_year,
                    school_id=teacher.school_id,
                    school_name=teacher.school_name
                )
            
            # DEBUGGING LOGIC
            print(f"DEBUG_ATTENDANCE: Request for Class='{class_name}', Sec='{section}'")
            print(f"DEBUG_ATTENDANCE: Teacher SchoolID='{teacher.school_id}'")

            # 2. Fetch Students from Student model directly
            # Relaxed filtering to handle case sensitivity and formatting differences
            # Try to find ANY students in this class first
            all_class_students = Student.objects.filter(applying_class__iexact=class_name)
            
            # Fallback logic REMOVED for strict matching
            if not all_class_students.exists():
                print(f"DEBUG_ATTENDANCE: No students found for strict class match '{class_name}'")
            
            print(f"DEBUG_ATTENDANCE: Found {all_class_students.count()} students in class (before section/school filter)")
            
            # Print sample to see what data looks like
            if all_class_students.exists():
                s = all_class_students.first()
                print(f"DEBUG_ATTENDANCE: Sample Student - Name: {s.student_name}, Section(field): '{s.section}', School: {s.school_id}")

            students = all_class_students
            
            # Apply section filter if provided
            if section:
                # FIRST: Try strict match
                # Check for "A", "Section A", "a"
                section_students = students.filter(
                    Q(section__iexact=section) | 
                    Q(section__iexact=f"Section {section}")
                ).distinct()
                
                print(f"DEBUG_ATTENDANCE: Filtering for section '{section}'")
                print(f"DEBUG_ATTENDANCE: Found {section_students.count()} strictly matching students.")
                
                # Update students queryset
                # If 0 found, we return 0. NO FALLBACKS.
                students = section_students

            # Filter by school if possible to avoid cross-school data leak
            if teacher.school_id:
                students = students.filter(school__school_id=teacher.school_id)
                print(f"DEBUG_ATTENDANCE: Count after School ID filter: {students.count()}")

            
            # 3. Fetch existing attendance for the date
            attendance_map = {}
            session_marked_at = None
            session_marked_by_name = None
            if date_str:
                attendances = Attendance.objects.filter(
                    class_obj=class_obj,
                    date=date_str
                ).order_by('created_at')
                for att in attendances:
                    attendance_map[att.student_id] = {
                        'status': att.status,
                        'id': att.id,
                        'remarks': att.remarks,
                        'created_at': att.created_at.isoformat() if att.created_at else None
                    }
                    if session_marked_at is None and att.created_at:
                        session_marked_at = att.created_at
                        session_marked_by_name = (att.teacher_name or (att.marked_by and f"{att.marked_by.first_name or ''} {att.marked_by.last_name or ''}".strip()) or None)

            # 4. One-hour edit window: can_edit if session was marked within last 1 hour
            from datetime import timedelta
            can_edit = True
            if session_marked_at:
                now = timezone.now()
                can_edit = (now - session_marked_at) <= timedelta(hours=1)

            # 5. Construct Response
            student_data = []
            for student in students:
                # Prefer student_id (e.g. STUD-001) for display; fallback to admission_number or pk
                student_id_display = getattr(student, 'student_id', None) or getattr(student, 'student_id_string', None)
                if not student_id_display:
                    student_id_display = student.admission_number or str(student.pk)
                roll_no = student.admission_number or f"ROLL-{student.pk}"
                att_info = attendance_map.get(str(student.pk), {})
                if not att_info:
                    att_info = attendance_map.get(student.user_id, {})
                status_val = att_info.get('status') if att_info else None
                student_data.append({
                    'id': student.pk,
                    'name': student.student_name,
                    'student_id': student_id_display,
                    'rollNo': roll_no,
                    'avatarInitials': "".join([n[0] for n in student.student_name.split()[:2]]).upper(),
                    'status': status_val,
                    'attendance_id': att_info.get('id'),
                    'remarks': att_info.get('remarks', ''),
                    'created_at': att_info.get('created_at')
                })

            return Response({
                'class_id': class_obj.id,
                'students': student_data,
                'marked_at': session_marked_at.isoformat() if session_marked_at else None,
                'can_edit': can_edit,
                'marked_by_teacher_name': session_marked_by_name,
            })
            
        except Exception as e:
            import logging
            logger = logging.getLogger(__name__)
            logger.error(f"Error fetching students for attendance: {str(e)}")
            return Response(
                {'error': str(e)},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )

    @action(detail=False, methods=['post'])
    def bulk_save_attendance(self, request):
        """
        Bulk save attendance records.
        Body: {
            "class_id": 1,
            "date": "2025-01-08",
            "records": [
                {"student_id": "email@example.com", "status": "present"},
                ...
            ]
        }
        """
        class_id = request.data.get('class_id')
        date_str = request.data.get('date')
        records = request.data.get('records', [])
        
        if not class_id or not date_str:
            return Response({'error': 'class_id and date are required'}, status=status.HTTP_400_BAD_REQUEST)

        # Validate Date: Attendance can only be marked for TODAY
        try:
            from datetime import datetime
            request_date = datetime.strptime(date_str, '%Y-%m-%d').date()
            today = timezone.now().date()
            if request_date != today:
                return Response(
                    {'error': f'Attendance can only be marked for today ({today}). You cannot mark for {request_date}.'},
                    status=status.HTTP_400_BAD_REQUEST
                )
        except ValueError:
            return Response({'error': 'Invalid date format. Use YYYY-MM-DD'}, status=status.HTTP_400_BAD_REQUEST)
            
        try:
            teacher = Teacher.objects.get(user=request.user)
            class_obj = Class.objects.get(id=class_id)
            
            from datetime import timedelta
            created_count = 0
            updated_count = 0
            now = timezone.now()

            for record in records:
                student_id = record.get('student_id')
                status_val = record.get('status')
                if not status_val or status_val not in ('present', 'absent', 'late'):
                    continue
                try:
                    student = Student.objects.get(pk=student_id)
                except Student.DoesNotExist:
                    continue

                existing = Attendance.objects.filter(
                    class_obj=class_obj,
                    student=student,
                    date=date_str
                ).first()
                if existing and existing.created_at:
                    if (now - existing.created_at) > timedelta(hours=1):
                        continue  # Past 1-hour edit window; skip update
                obj, created = Attendance.objects.update_or_create(
                    class_obj=class_obj,
                    student=student,
                    date=date_str,
                    defaults={
                        'status': status_val,
                        'remarks': record.get('remarks', ''),
                        'student_name': student.student_name,
                        'teacher_name': f"{teacher.first_name} {teacher.last_name or ''}".strip() or teacher.employee_no,
                        'marked_by': teacher,
                        'school_id': teacher.school_id,
                        'school_name': teacher.school_name
                    }
                )
                if created:
                    created_count += 1
                else:
                    updated_count += 1
                    
            return Response({
                'message': 'Attendance saved successfully',
                'created': created_count,
                'updated': updated_count
            })
            
        except Class.DoesNotExist:
            return Response({'error': 'Class not found'}, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            return Response({'error': str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class AssignmentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Assignment management"""
    queryset = Assignment.objects.all()
    serializer_class = AssignmentSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher']
    search_fields = ['title', 'description']
    ordering_fields = ['due_date', 'created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """Filter assignments by current teacher"""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            return Assignment.objects.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            return Assignment.objects.none()

    def create(self, request, *args, **kwargs):
        """Override create to handle unassigned classes."""
        try:
            data = request.data.copy()
            class_id_val = data.get('class_id')
            target_class = data.get('target_class') or data.get('class_name')
            target_section = data.get('target_section') or data.get('section')
            
            if (not class_id_val or class_id_val == 'null' or class_id_val == '') and target_class and target_section:
                try:
                    teacher = Teacher.objects.filter(user=request.user).first()
                    if teacher:
                        data['target_class'] = target_class
                        data['target_section'] = target_section
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        target_class_obj = classes.order_by('-created_at').first()
                        if not target_class_obj:
                            school_name_val = teacher.school_name if hasattr(teacher, 'school_name') else None
                            target_class_obj = Class.objects.create(
                                name=target_class, section=target_section, teacher=teacher,
                                school_id=teacher.school_id, school_name=school_name_val, academic_year='2025-2026'
                            )
                        if target_class_obj:
                            data['class_id'] = target_class_obj.id
                except Exception as e:
                    print(f"Error in Assignment Class Resolution: {e}")

            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
        except Exception as e:
            return Response({"detail": f"Error creating assignment: {str(e)}"}, status=status.HTTP_400_BAD_REQUEST)

    def perform_create(self, serializer):
        """Auto-assign teacher on create"""
        try:
            teacher = Teacher.objects.filter(user=self.request.user).first()
            if teacher:
                instance_data = serializer.validated_data
                if not instance_data.get('class_obj'):
                    target_class = self.request.data.get('target_class') or self.request.data.get('class_name')
                    target_section = self.request.data.get('target_section') or self.request.data.get('section')
                    if target_class and target_section:
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        fallback_class = classes.order_by('-created_at').first()
                        if fallback_class:
                           serializer.save(teacher=teacher, class_obj=fallback_class)
                           return
                serializer.save(teacher=teacher)
            else:
                from rest_framework.exceptions import ValidationError
                raise ValidationError({"detail": "No Teacher profile found for this user."})
        except Exception as e:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"detail": f"Error saving assignment: {str(e)}"})


class ExamViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Exam management"""
    queryset = Exam.objects.all()
    serializer_class = ExamSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher']
    search_fields = ['title', 'description']
    ordering_fields = ['exam_date', 'created_at']
    ordering = ['-exam_date']
    
    def get_queryset(self):
        """Filter exams by current teacher"""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            return Exam.objects.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            return Exam.objects.none()

    def _is_slot_filled(self, class_obj, exam_date_dt, exclude_exam_id=None):
        """Check if the same class/section/date-time slot is already used by another exam (teacher or management)."""
        from datetime import timedelta
        if not class_obj or not exam_date_dt:
            return False
        # Normalize to minute precision
        dt = exam_date_dt.replace(second=0, microsecond=0)
        dt_end = dt + timedelta(minutes=1)
        # Teacher exams: same class, same datetime
        qs = Exam.objects.filter(class_obj=class_obj, exam_date__gte=dt, exam_date__lt=dt_end)
        if exclude_exam_id is not None:
            qs = qs.exclude(pk=exclude_exam_id)
        if qs.exists():
            return True
        # Management exams: same class, same datetime; section matches or management uses "ALL"
        from django.db.models import Q
        section_val = (class_obj.section or '').strip()
        mgmt_qs = Examination_management.objects.filter(
            Exam_Class__iexact=class_obj.name,
            Exam_Date__gte=dt,
            Exam_Date__lt=dt_end,
        ).filter(Q(Exam_Section__iexact=section_val) | Q(Exam_Section__iexact='ALL'))
        if class_obj.school_id:
            mgmt_qs = mgmt_qs.filter(school_id=class_obj.school_id)
        if mgmt_qs.exists():
            return True
        return False

    def create(self, request, *args, **kwargs):
        """Override create to handle unassigned classes and slot conflict."""
        try:
            data = request.data.copy()
            class_id_val = data.get('class_id')
            target_class = data.get('target_class') or data.get('class_name')
            target_section = data.get('target_section') or data.get('section')
            
            if (not class_id_val or class_id_val == 'null' or class_id_val == '') and target_class and target_section:
                try:
                    teacher = Teacher.objects.filter(user=request.user).first()
                    if teacher:
                        data['target_class'] = target_class
                        data['target_section'] = target_section
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        target_class_obj = classes.order_by('-created_at').first()
                        if not target_class_obj:
                            school_name_val = teacher.school_name if hasattr(teacher, 'school_name') else None
                            target_class_obj = Class.objects.create(
                                name=target_class, section=target_section, teacher=teacher,
                                school_id=teacher.school_id, school_name=school_name_val, academic_year='2025-2026'
                            )
                        if target_class_obj:
                            data['class_id'] = target_class_obj.id
                except Exception as e:
                    print(f"Error in Exam Class Resolution: {e}")

            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            valid = serializer.validated_data
            class_obj = valid.get('class_obj')
            if not class_obj and data.get('class_id'):
                try:
                    class_obj = Class.objects.get(pk=int(data['class_id']))
                except (Class.DoesNotExist, (ValueError, TypeError)):
                    class_obj = None
            exam_date_raw = valid.get('exam_date') or data.get('exam_date')
            if class_obj and exam_date_raw:
                try:
                    exam_date_dt = exam_date_raw if hasattr(exam_date_raw, 'replace') else parse_datetime(str(exam_date_raw))
                    if exam_date_dt and self._is_slot_filled(class_obj, exam_date_dt, exclude_exam_id=None):
                        return Response(
                            {"detail": "The slot is filled.", "code": "slot_filled"},
                            status=status.HTTP_400_BAD_REQUEST,
                        )
                except (ValueError, TypeError):
                    pass
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
        except Exception as e:
            return Response({"detail": f"Error creating exam: {str(e)}"}, status=status.HTTP_400_BAD_REQUEST)

    def update(self, request, *args, **kwargs):
        """Override update to check slot conflict (exclude current exam)."""
        partial = kwargs.get('partial', False)
        instance = self.get_object()
        serializer = self.get_serializer(instance, data=request.data, partial=partial)
        serializer.is_valid(raise_exception=True)
        valid = serializer.validated_data
        class_obj = valid.get('class_obj') or instance.class_obj
        exam_date_raw = valid.get('exam_date', instance.exam_date)
        if class_obj and exam_date_raw:
            try:
                exam_date_dt = exam_date_raw if hasattr(exam_date_raw, 'replace') else parse_datetime(str(exam_date_raw))
                if exam_date_dt and self._is_slot_filled(class_obj, exam_date_dt, exclude_exam_id=instance.pk):
                    return Response(
                        {"detail": "The slot is filled.", "code": "slot_filled"},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
            except (ValueError, TypeError):
                pass
        self.perform_update(serializer)
        return Response(serializer.data)
            
    def perform_create(self, serializer):
        """Create exam and corresponding assignment"""
        teacher = Teacher.objects.filter(user=self.request.user).first()
        if not teacher:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"detail": "No Teacher profile found"})
            
        exam = serializer.save(teacher=teacher)
        
        # Auto-create assignment for this exam
        try:
            school_id = exam.school_id
            school_name = exam.school_name
            if not school_id and exam.class_obj and exam.class_obj.school_id:
                 school_id = exam.class_obj.school_id
                 school_name = exam.class_obj.school_name

            desc_parts = []
            if exam.description:
                desc_parts.append(f"{exam.description}")
            if exam.instructions:
                desc_parts.append(f"Instructions: {exam.instructions}")
            if exam.exam_type:
                desc_parts.append(f"Type: {exam.exam_type}")
            if exam.duration_minutes:
                desc_parts.append(f"Duration: {exam.duration_minutes} min")
            if exam.total_marks:
                desc_parts.append(f"Marks: {exam.total_marks}")
            if exam.room_no:
                desc_parts.append(f"Room: {exam.room_no}")

            full_description = " | ".join(desc_parts)

            Assignment.objects.create(
                class_obj=exam.class_obj,
                teacher=exam.teacher,
                school_id=school_id,
                school_name=school_name,
                title=f"Exam: {exam.title}",
                description=full_description,
                due_date=exam.exam_date,
                target_class=exam.target_class,
                target_section=exam.target_section
            )
        except Exception as e:
            print(f"Failed to auto-create assignment for exam {exam.id}: {e}")

    @action(detail=False, methods=['get'], url_path='for_grades')
    def for_grades(self, request):
        """
        Return all exams for the given class + section + exam_type in the teacher's school.
        Used by the Grades screen so any teacher sees all subjects (e.g. Telugu, Hindi)
        that have that exam type for that class/section, not only their own exams.
        Query params: class_name, section, exam_type (all required).
        """
        class_name = (request.query_params.get('class_name') or '').strip()
        section = (request.query_params.get('section') or '').strip()
        exam_type = (request.query_params.get('exam_type') or '').strip()
        if not class_name or not section or not exam_type:
            return Response(
                {'detail': 'class_name, section and exam_type are required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            teacher = Teacher.objects.get(user=request.user)
        except Teacher.DoesNotExist:
            return Response({'detail': 'Teacher profile not found.'}, status=status.HTTP_404_NOT_FOUND)
        school_id = getattr(teacher, 'school_id', None) or (teacher.department and teacher.department.school and teacher.department.school.school_id)
        classes_qs = Class.objects.filter(name__iexact=class_name, section__iexact=section)
        if school_id:
            classes_qs = classes_qs.filter(school_id=school_id)
        else:
            classes_qs = classes_qs.filter(teacher=teacher)
        class_ids = list(classes_qs.values_list('id', flat=True))
        if not class_ids:
            return Response([])
        exams = Exam.objects.filter(
            class_obj_id__in=class_ids,
            exam_type__iexact=exam_type,
        ).order_by('subject', 'exam_date')
        serializer = self.get_serializer(exams, many=True)
        return Response(serializer.data)


class GradeViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Exam Score/Grade management - manages marks obtained on exams (not student class sections)"""
    queryset = Grade.objects.all()
    serializer_class = GradeSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    ordering_fields = ['created_at']
    ordering = ['-created_at']

    @action(detail=False, methods=['post'])
    def bulk_save(self, request):
        """
        Bulk save grades for a specific class/subject/exam combination.
        If exam_id is provided, update that exam's grades (no duplicate exam created).
        """
        exam_id = request.data.get('exam_id')
        class_name = request.data.get('class_name')
        section = request.data.get('section')
        subject = request.data.get('subject')
        exam_type = request.data.get('exam_type')
        exam_date_str = request.data.get('exam_date')
        total_marks = request.data.get('total_marks', 100)
        grades_data = request.data.get('grades', [])

        print(f"DEBUG_BULK_SAVE: exam_id={exam_id}, class={class_name}, section={section}, subject={subject}, date={exam_date_str}")

        try:
            teacher = Teacher.objects.get(user=request.user)
        except Teacher.DoesNotExist:
            return Response({'error': 'Teacher profile not found'}, status=status.HTTP_404_NOT_FOUND)

        exam = None
        exam_created = False

        # If exam_id provided, use that exam (update existing grades — no new exam)
        if exam_id is not None:
            try:
                exam = Exam.objects.get(id=exam_id, teacher=teacher)
            except Exam.DoesNotExist:
                exam = Exam.objects.filter(id=exam_id).first()
                if not exam:
                    return Response({'error': 'Exam not found.'}, status=status.HTTP_404_NOT_FOUND)
            exam.total_marks = total_marks
            exam.passing_marks = request.data.get('passing_marks', 40)
            exam.teacher = teacher
            exam.save()
            print(f"DEBUG_BULK_SAVE: Using existing exam ID: {exam.id} (update grades)")
        else:
            if not all([class_name, section, subject, exam_type, exam_date_str]):
                return Response({'error': 'All setup fields are required'}, status=status.HTTP_400_BAD_REQUEST)

            # 1. Find or create Class
            class_query = Q(name__iexact=class_name)
            if "Class " in class_name:
                short_name = class_name.replace("Class ", "").strip()
                class_query |= Q(name__iexact=short_name)
            elif class_name.isdigit():
                full_name = f"Class {class_name}"
                class_query |= Q(name__iexact=full_name)

            class_obj = Class.objects.filter(
                class_query,
                section__iexact=section,
                school_id=teacher.school_id
            ).first()

            if not class_obj:
                print(f"DEBUG_BULK_SAVE: Class not found, creating new: {class_name} {section}")
                class_obj = Class.objects.create(
                    name=class_name,
                    section=section,
                    academic_year='2025-2026',
                    school_id=teacher.school_id,
                    teacher=teacher,
                    school_name=teacher.school_name
                )
            else:
                print(f"DEBUG_BULK_SAVE: Found existing class ID: {class_obj.id}")

            save_exam_type = exam_type
            if " Exam" in exam_type:
                save_exam_type = exam_type.replace(" Exam", "").strip()
            elif " exam" in exam_type:
                save_exam_type = exam_type.replace(" exam", "").strip()

            # 2. Find or create Exam
            exam = Exam.objects.filter(
                class_obj=class_obj,
                subject=subject,
                exam_type__iexact=save_exam_type,
                exam_date__date=exam_date_str
            ).first()

            if exam:
                print(f"DEBUG_BULK_SAVE: Found existing exam ID: {exam.id}, updating grades")
                exam.total_marks = total_marks
                exam.passing_marks = request.data.get('passing_marks', 40)
                exam.teacher = teacher
                exam.save()
            else:
                print(f"DEBUG_BULK_SAVE: Exam not found for date {exam_date_str}, creating new...")
                exam = Exam.objects.create(
                    class_obj=class_obj,
                    subject=subject,
                    exam_type=save_exam_type,
                    exam_date=exam_date_str,
                    title=f"{exam_type} - {subject}",
                    teacher=teacher,
                    total_marks=total_marks,
                    passing_marks=request.data.get('passing_marks', 40),
                    school_id=teacher.school_id,
                    school_name=teacher.school_name
                )
                exam_created = True

        # 3. Save Grades
        saved_count = 0
        for entry in grades_data:
            student_id = entry.get('student_id') # This is the email (PK)
            marks = entry.get('marks')
            
            if student_id and marks is not None and (isinstance(marks, (int, float))):
                if marks >= 0:
                    Grade.objects.update_or_create(
                        exam=exam,
                        student_id=student_id,
                        defaults={
                            'marks_obtained': marks,
                            'school_id': teacher.school_id,
                            'school_name': teacher.school_name
                        }
                    )
                    saved_count += 1

        print(f"DEBUG_BULK_SAVE: Successfully saved {saved_count} grades for exam {exam.id}")

        return Response({
            'message': f'Successfully saved {saved_count} grades',
            'exam_id': exam.id,
            'exam_created': exam_created,
            'saved_count': saved_count
        })


class TimetableViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Timetable management"""
    queryset = Timetable.objects.all()
    serializer_class = TimetableSerializer
    permission_classes = [IsAuthenticated, IsAdminOrTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher', 'day_of_week']
    search_fields = ['subject']
    ordering_fields = ['day_of_week', 'start_time']
    ordering = ['day_of_week', 'start_time']
    pagination_class = None  # Disable pagination to return all entries
    
    def get_queryset(self):
        """Filter timetables"""
        # Prepare optimized queryset
        # Start with base queryset (filters by school)
        queryset = super().get_queryset().select_related(
            'teacher', 'teacher__user', 'teacher__department',
            'class_obj', 'class_obj__department',
            'class_obj__teacher', 'class_obj__teacher__user', 'class_obj__teacher__department'
        )
        
        # Support filtering by teacher_id (useful for Management viewing a specific teacher)
        teacher_id = self.request.query_params.get('teacher_id')
        if teacher_id:
            return queryset.filter(teacher__employee_no=teacher_id)
            
        # Fallback: try to filter by current user as teacher
        try:
            teacher = Teacher.objects.get(user=self.request.user)
            return queryset.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            # If management/admin and didn't specify teacher, return the school-filtered queryset
            return queryset

    
    @action(detail=False, methods=['delete'], url_path='delete-by-teacher')
    def delete_by_teacher(self, request):
        """Delete all timetable entries for a specific teacher"""
        teacher_id = request.query_params.get('teacher_id')
        if not teacher_id:
            return Response({'error': 'teacher_id parameter required'}, status=status.HTTP_400_BAD_REQUEST)
        
        # Find teacher by employee_no
        try:
            teacher = Teacher.objects.get(employee_no=teacher_id)
        except Teacher.DoesNotExist:
            return Response({'error': f'Teacher {teacher_id} not found'}, status=status.HTTP_404_NOT_FOUND)
        
        # Delete all timetables for this teacher
        deleted_info = Timetable.objects.filter(teacher=teacher).delete()
        deleted_count = deleted_info[0] if deleted_info else 0
        
        return Response({
            'message': f'Deleted {deleted_count} timetable entries for teacher {teacher.first_name} {teacher.last_name}',
            'deleted_count': deleted_count
        }, status=status.HTTP_200_OK)
    
    @action(detail=False, methods=['post'], url_path='delete-selected')
    def delete_selected(self, request):
        """Delete specific timetable entries by their IDs"""
        entry_ids = request.data.get('entry_ids', [])
        
        if not entry_ids:
            return Response({'error': 'entry_ids required'}, status=status.HTTP_400_BAD_REQUEST)
        
        if not isinstance(entry_ids, list):
            return Response({'error': 'entry_ids must be a list'}, status=status.HTTP_400_BAD_REQUEST)
        
        # Delete the specified entries
        deleted_info = Timetable.objects.filter(id__in=entry_ids).delete()
        deleted_count = deleted_info[0] if deleted_info else 0
        
        return Response({
            'message': f'Deleted {deleted_count} timetable entries',
            'deleted_count': deleted_count
        }, status=status.HTTP_200_OK)




class StudyMaterialViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for StudyMaterial management"""
    queryset = StudyMaterial.objects.all()
    serializer_class = StudyMaterialSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher']
    search_fields = ['title', 'description']
    ordering_fields = ['created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """Show only study materials uploaded by the current teacher (teacher portal)."""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            return StudyMaterial.objects.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            return StudyMaterial.objects.none()

    def create(self, request, *args, **kwargs):
        """Override create to handle unassigned classes. PDF only, max 40 MB."""
        try:
            # Validate file: PDF only, max 40 MB
            file_obj = request.FILES.get('file')
            if file_obj:
                size_mb = file_obj.size / (1024 * 1024)
                if size_mb > 40:
                    return Response(
                        {'detail': 'File size must not exceed 40 MB.'},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
                name = (file_obj.name or '').lower()
                if not name.endswith('.pdf'):
                    return Response(
                        {'detail': 'Only PDF files are allowed for study materials.'},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
            # Build a mutable dict without request.data.copy() so we don't deepcopy
            # file objects (BufferedRandom), which causes "cannot pickle 'BufferedRandom'"
            data = {k: request.data.get(k) for k in request.data}
            print(f"DEBUG: StudyMaterial.create called with data: {data}")
            
            # Handle unassigned classes
            class_id_val = data.get('class_id')
            target_class = data.get('target_class') or data.get('class_name')
            target_section = data.get('target_section') or data.get('section')
            
            print(f"DEBUG: Initial class_id_val: {class_id_val}, target: {target_class}/{target_section}")
            
            # Ensure target fields are set in data for serializer
            if target_class: data['target_class'] = target_class
            if target_section: data['target_section'] = target_section
            
            if (not class_id_val or class_id_val == 'null' or class_id_val == '') and target_class and target_section:
                try:
                    teacher = Teacher.objects.filter(user=request.user).first()
                    if teacher:
                        
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        
                        target_class_obj = classes.order_by('-created_at').first()
                        print(f"DEBUG: target_class_obj found: {target_class_obj}")
                        
                        if not target_class_obj:
                            school_name_val = teacher.school_name if hasattr(teacher, 'school_name') else None
                            target_class_obj = Class.objects.create(
                                name=target_class,
                                section=target_section,
                                teacher=teacher,
                                school_id=teacher.school_id,
                                school_name=school_name_val,
                                academic_year='2025-2026'
                            )
                            print(f"DEBUG: target_class_obj created: {target_class_obj.id}")
                            
                        if target_class_obj:
                            data['class_id'] = target_class_obj.id
                    else:
                        print("DEBUG: No teacher profile found for user")
                except Exception as e:
                    print(f"DEBUG Error in StudyMaterial Class Resolution: {e}")
                    import traceback
                    traceback.print_exc()

            print(f"DEBUG: Final data for serializer: {data}")
            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
        except Exception as e:
            print(f"DEBUG Outer create error: {e}")
            import traceback
            traceback.print_exc()
            return Response({"detail": f"Error creating study material: {str(e)}"}, status=status.HTTP_400_BAD_REQUEST)

    def perform_create(self, serializer):
        """Auto-assign teacher on create"""
        try:
            teacher = Teacher.objects.filter(user=self.request.user).first()
            if teacher:
                # Calculate file size if file present
                file_obj = self.request.FILES.get('file')
                if file_obj:
                    # Size in MB
                    try:
                        serializer.validated_data['file_size'] = round(file_obj.size / (1024 * 1024), 2)
                    except Exception as e:
                        print(f"DEBUG: Error calculating file size: {e}")

                # Last ditch check for class_obj since DB seems to have NOT NULL constraint
                instance_data = serializer.validated_data
                if not instance_data.get('class_obj'):
                    print("DEBUG: class_obj is missing in validated_data, searching fallback")
                    # Try to find class from target_class/section if they are in the data
                    target_class = self.request.data.get('target_class') or self.request.data.get('class_name')
                    target_section = self.request.data.get('target_section') or self.request.data.get('section')
                    if target_class and target_section:
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        fallback_class = classes.order_by('-created_at').first()
                        if fallback_class:
                           print(f"DEBUG: Found fallback_class: {fallback_class.id}")
                           serializer.save(teacher=teacher, class_obj=fallback_class)
                           return

                    # If still no class_obj and DB might fail, let's at least log it
                    print("DEBUG: Saving WITHOUT class_obj - expect DB failure if NOT NULL")

                serializer.save(teacher=teacher)
            else:
                from rest_framework.exceptions import ValidationError
                raise ValidationError({"detail": "No Teacher profile found for this user."})
        except Exception as e:
            from rest_framework.exceptions import ValidationError
            print(f"DEBUG: Error in perform_create: {e}")
            raise ValidationError({"detail": f"Error saving study material: {str(e)}"})


class ProjectViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Project management. Form fields: title, description, subject, due_date, class_id."""
    queryset = Project.objects.all()
    serializer_class = ProjectSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher', 'subject']
    search_fields = ['title', 'description']
    ordering_fields = ['due_date', 'created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """Filter projects by current teacher"""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            return Project.objects.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            return Project.objects.none()

    def create(self, request, *args, **kwargs):
        """Create project. Accepts title, description, subject, due_date, class_id (or subject parsed to class/section)."""
        try:
            data = request.data.copy()
            class_id_val = data.get('class_id')
            target_class = data.get('target_class') or data.get('class_name')
            target_section = data.get('target_section') or data.get('section')
            if not target_class and not target_section:
                subject = (data.get('subject') or '').strip()
                if subject and subject != 'General':
                    parts = subject.rsplit(maxsplit=1)
                    if len(parts) == 2:
                        target_class, target_section = parts[0], parts[1]
                        data['target_class'] = target_class
                        data['target_section'] = target_section

            if (not class_id_val or class_id_val == 'null' or class_id_val == '') and target_class and target_section:
                try:
                    teacher = Teacher.objects.filter(user=request.user).first()
                    if teacher:
                        data['target_class'] = target_class
                        data['target_section'] = target_section
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        target_class_obj = classes.order_by('-created_at').first()
                        if not target_class_obj:
                            school_name_val = teacher.school_name if hasattr(teacher, 'school_name') else None
                            target_class_obj = Class.objects.create(
                                name=target_class, section=target_section, teacher=teacher,
                                school_id=teacher.school_id, school_name=school_name_val, academic_year='2025-2026'
                            )
                        if target_class_obj:
                            data['class_id'] = target_class_obj.id
                except Exception as e:
                    print(f"Error in Project Class Resolution: {e}")

            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
        except Exception as e:
            return Response({"detail": f"Error creating project: {str(e)}"}, status=status.HTTP_400_BAD_REQUEST)

    def perform_create(self, serializer):
        """Auto-assign teacher on create"""
        try:
            teacher = Teacher.objects.filter(user=self.request.user).first()
            if teacher:
                instance_data = serializer.validated_data
                if not instance_data.get('class_obj'):
                    target_class = self.request.data.get('target_class') or self.request.data.get('class_name')
                    target_section = self.request.data.get('target_section') or self.request.data.get('section')
                    if target_class and target_section:
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        fallback_class = classes.order_by('-created_at').first()
                        if fallback_class:
                           serializer.save(teacher=teacher, class_obj=fallback_class)
                           return
                serializer.save(teacher=teacher)
            else:
                from rest_framework.exceptions import ValidationError
                raise ValidationError({"detail": "No Teacher profile found for this user."})
        except Exception as e:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"detail": f"Error saving project: {str(e)}"})


class StudentProjectViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Student Project Status management"""
    queryset = StudentProject.objects.all()
    serializer_class = StudentProjectSerializer
    permission_classes = [IsAuthenticated] # Allow both teachers and students
    filter_backends = [DjangoFilterBackend, filters.SearchFilter]
    filterset_fields = ['project', 'student', 'status']
    
    def get_queryset(self):
        """Filter projects based on user role"""
        user = self.request.user
        
        # If student, return their own projects
        if hasattr(user, 'student_profile'):
            return StudentProject.objects.filter(student=user.student_profile)
            
        # If teacher, return projects for their classes
        if hasattr(user, 'teacher_profile'):
            return StudentProject.objects.filter(project__teacher=user.teacher_profile)
            
        return StudentProject.objects.none()


class TaskViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Task management"""
    queryset = Task.objects.all()
    serializer_class = TaskSerializer
    permission_classes = [IsAuthenticated] # Allow both teachers and students
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher', 'category', 'priority']
    search_fields = ['title', 'description', 'subject']
    ordering_fields = ['due_date', 'created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """Filter tasks based on user role"""
        user = self.request.user
        
        # If student, return tasks for their class
        if hasattr(user, 'student_profile') and user.student_profile.current_class:
            return Task.objects.filter(class_obj=user.student_profile.current_class)
            
        # If teacher, return tasks created by them
        # Safe lookup for teacher
        teacher = Teacher.objects.filter(user=user).first()
        if teacher:
            return Task.objects.filter(teacher=teacher)
            
        return Task.objects.none()

    def create(self, request, *args, **kwargs):
        """Override create to handle unassigned classes."""
        try:
            data = request.data.copy()
            class_id_val = data.get('class_id')
            target_class = data.get('target_class') or data.get('class_name')
            target_section = data.get('target_section') or data.get('section')
            
            if (not class_id_val or class_id_val == 'null' or class_id_val == '') and target_class and target_section:
                try:
                    teacher = Teacher.objects.filter(user=request.user).first()
                    if teacher:
                        data['target_class'] = target_class
                        data['target_section'] = target_section
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        target_class_obj = classes.order_by('-created_at').first()
                        if not target_class_obj:
                            school_name_val = teacher.school_name if hasattr(teacher, 'school_name') else None
                            target_class_obj = Class.objects.create(
                                name=target_class, section=target_section, teacher=teacher,
                                school_id=teacher.school_id, school_name=school_name_val, academic_year='2025-2026'
                            )
                        if target_class_obj:
                            data['class_id'] = target_class_obj.id
                except Exception as e:
                    print(f"Error in Task Class Resolution: {e}")

            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
        except Exception as e:
            return Response({"detail": f"Error creating task: {str(e)}"}, status=status.HTTP_400_BAD_REQUEST)

    def perform_create(self, serializer):
        """Auto-assign teacher on create"""
        try:
            teacher = Teacher.objects.filter(user=self.request.user).first()
            if teacher:
                instance_data = serializer.validated_data
                if not instance_data.get('class_obj'):
                    target_class = self.request.data.get('target_class') or self.request.data.get('class_name')
                    target_section = self.request.data.get('target_section') or self.request.data.get('section')
                    if target_class and target_section:
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        fallback_class = classes.order_by('-created_at').first()
                        if fallback_class:
                           serializer.save(teacher=teacher, class_obj=fallback_class)
                           return
                serializer.save(teacher=teacher)
            else:
                from rest_framework.exceptions import ValidationError
                raise ValidationError({"detail": "No Teacher profile found for this user."})
        except Exception as e:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"detail": f"Error saving task: {str(e)}"})


class HomeworkViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Homework management"""
    queryset = Homework.objects.all()
    serializer_class = HomeworkSerializer
    permission_classes = [IsAuthenticated, IsTeacher]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['class_obj', 'teacher', 'priority', 'is_completed']
    search_fields = ['title', 'description', 'subject']
    ordering_fields = ['due_date', 'assigned_date', 'created_at']
    ordering = ['-assigned_date', '-created_at']
    
    def get_queryset(self):
        """Filter homework by current teacher"""
        user = self.request.user
        try:
            teacher = Teacher.objects.get(user=user)
            return Homework.objects.filter(teacher=teacher)
        except Teacher.DoesNotExist:
            return Homework.objects.none()

    def create(self, request, *args, **kwargs):
        """
        Override create to handle unassigned classes.
        """
        data = request.data.copy()
        
        # Handle priority case (just in case frontend sends Title Case)
        if 'priority' in data:
            data['priority'] = data['priority'].lower()

        # Handle unassigned classes (class_id missing or null)
        class_id_val = data.get('class_id')
        if (not class_id_val or class_id_val == 'null' or class_id_val == '') and data.get('target_class') and data.get('target_section'):
            try:
                teacher = Teacher.objects.filter(user=request.user).first()
                if teacher:
                    class_name = data.get('target_class')
                    section = data.get('target_section')
                    
                    # Search for existing class
                    classes = Class.objects.filter(name__iexact=class_name, section__iexact=section)
                    if teacher.school_id:
                        classes = classes.filter(school_id=teacher.school_id)
                    
                    target_class_obj = classes.order_by('-created_at').first()
                    
                    if not target_class_obj:
                        # Create the class on the fly if it doesn't exist
                        school_name_val = None
                        if teacher.department and teacher.department.school:
                            school_name_val = teacher.department.school.school_name
                        elif hasattr(teacher, 'school') and teacher.school:
                            school_name_val = teacher.school.school_name

                        target_class_obj = Class.objects.create(
                            name=class_name,
                            section=section,
                            teacher=teacher,
                            school_id=teacher.school_id,
                            school_name=school_name_val,
                            academic_year='2025-2026' 
                        )
                        print(f"DEBUG: Created new class {class_name}-{section} for Homework")
                    
                    if target_class_obj:
                        data['class_id'] = target_class_obj.id
                        # Also sync target_class/section fields for redundancy
                        data['target_class'] = target_class_obj.name
                        data['target_section'] = target_class_obj.section

            except Exception as e:
                import traceback
                print(f"CRITICAL ERROR in Homework Class Resolution: {e}")
                traceback.print_exc()

        serializer = self.get_serializer(data=data)
        serializer.is_valid(raise_exception=True)
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)

    def perform_create(self, serializer):
        """Auto-assign teacher on create"""
        try:
            teacher = Teacher.objects.filter(user=self.request.user).first()
            if teacher:
                instance_data = serializer.validated_data
                if not instance_data.get('class_obj'):
                    target_class = self.request.data.get('target_class') or self.request.data.get('class_name')
                    target_section = self.request.data.get('target_section') or self.request.data.get('section')
                    if target_class and target_section:
                        classes = Class.objects.filter(name__iexact=target_class, section__iexact=target_section)
                        if teacher.school_id:
                            classes = classes.filter(school_id=teacher.school_id)
                        fallback_class = classes.order_by('-created_at').first()
                        if fallback_class:
                           serializer.save(teacher=teacher, class_obj=fallback_class)
                           return
                serializer.save(teacher=teacher)
            else:
                from rest_framework.exceptions import ValidationError
                raise ValidationError({"detail": "No Teacher profile found for this user."})
        except Exception as e:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({"detail": f"Error saving homework: {str(e)}"})


def _get_teacher_for_request(request):
    """Resolve Teacher for the current user (used by GET and PATCH)."""
    teacher = Teacher.objects.filter(user=request.user).first()
    if teacher:
        return teacher
    if request.user.email:
        teacher = Teacher.objects.filter(email=request.user.email).first()
        if teacher:
            if not teacher.user:
                teacher.user = request.user
                teacher.save()
            return teacher
    return None


@api_view(['GET', 'PATCH'])
@permission_classes([IsAuthenticated])
def teacher_profile(request):
    """Get or update current logged-in teacher's profile. PATCH accepts profile_photo (file) to sync with management."""
    teacher = _get_teacher_for_request(request)
    if not teacher:
        return Response(
            {'error': 'Teacher profile not found for this user'},
            status=status.HTTP_404_NOT_FOUND
        )

    if request.method == 'PATCH':
        profile_photo_file = request.FILES.get('profile_photo')
        if profile_photo_file:
            from django.core.files.storage import default_storage
            import os
            file_ext = os.path.splitext(profile_photo_file.name)[1] or '.jpg'
            timestamp = timezone.now().strftime('%Y%m%d_%H%M%S')
            filename = f'profile_photos/{timestamp}_{profile_photo_file.name}'
            saved_path = default_storage.save(filename, profile_photo_file)
            profile_photo_url = default_storage.url(saved_path)
            teacher.profile_photo = profile_photo_url
            teacher.save(update_fields=['profile_photo', 'updated_at'])
        serializer = TeacherSerializer(teacher, context={'request': request})
        return Response(serializer.data, status=status.HTTP_200_OK)

    serializer = TeacherSerializer(teacher, context={'request': request})
    return Response(serializer.data, status=status.HTTP_200_OK)


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def teacher_communications(request):
    """Get all communications for the current teacher"""
    # Get communications where teacher is sender or recipient
    communications = Communication.objects.filter(
        Q(sender=request.user) | Q(recipient=request.user)
    ).order_by('-created_at')
    
    serializer = CommunicationSerializer(communications, many=True)
    return Response(serializer.data, status=status.HTTP_200_OK)


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def teacher_chat_history(request):
    """Get chat history with a specific user"""
    user_id = request.query_params.get('user_id')
    if not user_id:
        return Response(
            {'error': 'user_id parameter is required'},
            status=status.HTTP_400_BAD_REQUEST
        )
    
    try:
        from main_login.models import User
        import uuid
        
        # Try to parse as UUID first
        try:
            uuid_obj = uuid.UUID(user_id)
            other_user = User.objects.get(user_id=uuid_obj)
        except (ValueError, User.DoesNotExist):
            # If not a valid UUID, try to find by email or username
            other_user = User.objects.filter(
                Q(email=user_id) | Q(username=user_id)
            ).first()
            
            if not other_user:
                return Response(
                    {'error': 'User not found'},
                    status=status.HTTP_404_NOT_FOUND
                )
    except Exception as e:
        import logging
        logger = logging.getLogger(__name__)
        logger.error(f'Error finding user for chat history: {str(e)}')
        return Response(
            {'error': f'Error finding user: {str(e)}'},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )
    
    # Get messages where current user is sender or recipient
    messages = Communication.objects.filter(
        (Q(sender=request.user) & Q(recipient=other_user)) |
        (Q(sender=other_user) & Q(recipient=request.user))
    ).order_by('created_at')
    
    serializer = CommunicationSerializer(messages, many=True)
    return Response(serializer.data, status=status.HTTP_200_OK)

@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def school_details(request):
    """Get school details including logo for the current teacher"""
    try:
        from super_admin.serializers import SchoolSerializer
        
        from main_login.utils import get_user_school
        school = get_user_school(request.user)
            
        if not school:
            return Response(
                {'error': 'School not found for this teacher'},
                status=status.HTTP_404_NOT_FOUND
            )
            
        # Serialize school data with request context for absolute URLs
        serializer = SchoolSerializer(school, context={'request': request})
        return Response(serializer.data, status=status.HTTP_200_OK)
    except Exception as e:
        import logging
        logger = logging.getLogger(__name__)
        logger.error(f'Error fetching school details: {str(e)}')
@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def dashboard_stats(request):
    """Get aggregated dashboard statistics for the teacher"""
    try:
        # Use filter().first() to match the pattern in ViewSets
        teacher = Teacher.objects.filter(user=request.user).first()
        if not teacher:
            return Response(
                {'error': 'Teacher profile not found'},
                status=status.HTTP_404_NOT_FOUND
            )
        
        # 1. Classes and Students
        classes = Class.objects.filter(teacher=teacher)
        total_classes = classes.count()
        
        # Get unique student count across all classes
        # ClassStudent -> student
        student_ids = ClassStudent.objects.filter(
            class_obj__in=classes
        ).values_list('student_id', flat=True).distinct()
        total_students = student_ids.count()
        
        # 2. Upcoming Exams (future dates)
        now = timezone.now()
        upcoming_exams = Exam.objects.filter(
            teacher=teacher,
            exam_date__gte=now
        ).count()
        
        # 3. Pending Assignments (due date in future)
        pending_assignments = Assignment.objects.filter(
            teacher=teacher,
            due_date__gte=now
        ).count()
        
        # 4. Total Results (Exam Scores given)
        # Count of exam scores/grades marked by this teacher
        # The mock data says "Total Results" - counting exam scores entered
        # Let's count total exam scores marked.
        total_results = Grade.objects.filter(
            exam__teacher=teacher
        ).count()
        
        # 5. Attendance Rate (Last 30 days)
        thirty_days_ago = now.date() - timezone.timedelta(days=30)
        attendances = Attendance.objects.filter(
            class_obj__in=classes,
            date__gte=thirty_days_ago
        )
        total_recs = attendances.count()
        present_recs = attendances.filter(status='present').count()
        
        attendance_rate_str = "0%"
        if total_recs > 0:
            rate = (present_recs / total_recs) * 100
            attendance_rate_str = f"{round(rate, 1)}%"
            
        # 6. Class Breakdown for UI
        classes_data = []
        for cls in classes:
            # Count students in this class
            cnt = ClassStudent.objects.filter(class_obj=cls).count()
            # Get subject if possible - Class model behaves like subject-based class in some systems,
            # but here Class model has 'name' (e.g. 10A).
            # The mock had 'subjects' list. Here we assume the class itself covers generalized subjects?
            # Or maybe we fetch subjects from Timetable?
            # For MVP, let's just return the class name and student count.
            subjects = Timetable.objects.filter(class_obj=cls).values_list('subject', flat=True).distinct()
            
            classes_data.append({
                'name': f"{cls.name} - {cls.section}",
                'students': cnt,
                'subjects': list(subjects) if subjects else ['General']
            })
            
        # 7. Average grade (from Grade model for this teacher's exams)
        grades_agg = Grade.objects.filter(exam__teacher=teacher).aggregate(avg=Avg('marks_obtained'))
        avg_grade_str = "N/A"
        if grades_agg.get('avg') is not None:
            avg_grade_str = f"{round(float(grades_agg['avg']), 1)}"
        
        # 7b. Pending grades: exams that have no grades entered yet
        exams_with_grades = Grade.objects.filter(exam__teacher=teacher).values_list('exam_id', flat=True).distinct()
        pending_grades_count = Exam.objects.filter(teacher=teacher).exclude(id__in=exams_with_grades).count()
        
        # 8. Other metrics for mock parity
        total_attendance_records = Attendance.objects.filter(class_obj__in=classes).count()
        total_study_materials = StudyMaterial.objects.filter(teacher=teacher).count()
        total_communications = Communication.objects.filter(
            Q(sender=request.user) | Q(recipient=request.user)
        ).count()
        total_timetable = Timetable.objects.filter(teacher=teacher).count()
        
        # New metrics for Projects and Tasks
        total_projects = Project.objects.filter(teacher=teacher).count()
        total_tasks = Task.objects.filter(teacher=teacher).count()
        total_homework = Homework.objects.filter(teacher=teacher).count()
        
        data = {
            'totalStudents': total_students,
            'totalClasses': total_classes,
            'upcomingExams': upcoming_exams,
            'pendingAssignments': pending_assignments,
            'totalResults': total_results,
            'attendanceRate': attendance_rate_str,
            'avgGrade': avg_grade_str, 
            'classes': classes_data,
            'totalAttendanceRecords': total_attendance_records,
            'totalStudyMaterials': total_study_materials,
            'totalGradesPending': pending_grades_count, 
            'totalCommunication': total_communications,
            'totalTimetableSlots': total_timetable,
            'projectsCount': total_projects,
            'tasksCount': total_tasks,
            'homeworkCount': total_homework
        }
        
        return Response(data, status=status.HTTP_200_OK)
        
    except Teacher.DoesNotExist:
        return Response(
            {'error': 'Teacher profile not found'},
            status=status.HTTP_404_NOT_FOUND
        )
    except Exception as e:
        import logging
        logger = logging.getLogger(__name__)
        logger.error(f'Error aggregating dashboard stats: {str(e)}')
        return Response(
            {'error': 'Failed to load dashboard stats'},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def attendance_calendar_dates(request):
    """
    For class teachers only: return list of dates in the given month when
    attendance was recorded for their assigned class. Used by the teacher portal
    calendar to show green only on those dates.
    """
    try:
        teacher = Teacher.objects.filter(user=request.user).first()
        if not teacher:
            return Response(
                {'is_class_teacher': False, 'class_name': None, 'section': None, 'dates': []},
                status=status.HTTP_200_OK
            )
        year = request.query_params.get('year')
        month = request.query_params.get('month')
        if not year or not month:
            return Response(
                {'error': 'year and month query params are required'},
                status=status.HTTP_400_BAD_REQUEST
            )
        try:
            year = int(year)
            month = int(month)
        except (TypeError, ValueError):
            return Response(
                {'error': 'year and month must be integers'},
                status=status.HTTP_400_BAD_REQUEST
            )
        if not teacher.is_class_teacher or not teacher.class_teacher_class or not teacher.class_teacher_section:
            return Response({
                'is_class_teacher': False,
                'class_name': None,
                'section': None,
                'dates': [],
            }, status=status.HTTP_200_OK)
        # Find class(es) matching assigned class/section and school
        classes_qs = Class.objects.filter(
            name=teacher.class_teacher_class,
            section=teacher.class_teacher_section,
        )
        if teacher.school_id:
            classes_qs = classes_qs.filter(school_id=teacher.school_id)
        if not classes_qs.exists():
            return Response({
                'is_class_teacher': True,
                'class_name': teacher.class_teacher_class,
                'section': teacher.class_teacher_section,
                'dates': [],
            }, status=status.HTTP_200_OK)
        # Distinct dates in this month when attendance was recorded for this class
        dates_qs = (
            Attendance.objects
            .filter(
                class_obj__in=classes_qs,
                date__year=year,
                date__month=month,
            )
            .values_list('date', flat=True)
            .distinct()
            .order_by('date')
        )
        date_strings = [d.isoformat() if hasattr(d, 'isoformat') else str(d) for d in dates_qs]
        return Response({
            'is_class_teacher': True,
            'class_name': teacher.class_teacher_class,
            'section': teacher.class_teacher_section,
            'dates': date_strings,
        }, status=status.HTTP_200_OK)
    except Exception as e:
        import logging
        logger = logging.getLogger(__name__)
        logger.error(f'Error in attendance_calendar_dates: {str(e)}')
        return Response(
            {'error': 'Failed to load calendar dates', 'dates': []},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsTeacher])
def attendance_summary(request):
    """
    For class teachers only: return attendance counts (present, absent, late, total)
    and attendance_rate for their assigned class on a given date.
    Used by the teacher portal calendar modal stat cards.
    """
    import logging
    logger = logging.getLogger(__name__)
    try:
        teacher = Teacher.objects.filter(user=request.user).first()
        if not teacher:
            return Response({
                'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0,
                'class_name': None, 'section': None,
            }, status=status.HTTP_200_OK)
        date_str = request.query_params.get('date')
        if not date_str:
            return Response(
                {'error': 'date query param is required (yyyy-MM-dd)'},
                status=status.HTTP_400_BAD_REQUEST
            )
        from datetime import datetime
        try:
            req_date = datetime.strptime(date_str, '%Y-%m-%d').date()
        except ValueError:
            return Response(
                {'error': 'date must be yyyy-MM-dd'},
                status=status.HTTP_400_BAD_REQUEST
            )
        if not teacher.is_class_teacher or not teacher.class_teacher_class or not teacher.class_teacher_section:
            return Response({
                'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0,
                'class_name': teacher.class_teacher_class, 'section': teacher.class_teacher_section,
            }, status=status.HTTP_200_OK)
        classes_qs = Class.objects.filter(
            name=teacher.class_teacher_class,
            section=teacher.class_teacher_section,
        )
        if teacher.school_id:
            classes_qs = classes_qs.filter(school_id=teacher.school_id)
        if not classes_qs.exists():
            return Response({
                'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0,
                'class_name': teacher.class_teacher_class, 'section': teacher.class_teacher_section,
            }, status=status.HTTP_200_OK)
        attendances = Attendance.objects.filter(
            class_obj__in=classes_qs,
            date=req_date,
        )
        present = attendances.filter(status='present').count()
        absent = attendances.filter(status='absent').count()
        late = attendances.filter(status='late').count()
        total = attendances.count()
        rate = round(100.0 * present / total, 1) if total else 0
        first_att = attendances.select_related('marked_by').first()
        marked_by_teacher_name = None
        if first_att:
            marked_by_teacher_name = first_att.teacher_name or (
                first_att.marked_by and f"{first_att.marked_by.first_name or ''} {first_att.marked_by.last_name or ''}".strip()
            ) or getattr(first_att.marked_by, 'employee_no', None)
        return Response({
            'present': present,
            'absent': absent,
            'late': late,
            'total': total,
            'attendance_rate': rate,
            'class_name': teacher.class_teacher_class,
            'section': teacher.class_teacher_section,
            'marked_by_teacher_name': marked_by_teacher_name,
        }, status=status.HTTP_200_OK)
    except Exception as e:
        logger.error(f'Error in attendance_summary: {str(e)}')
        return Response(
            {'error': 'Failed to load attendance summary', 'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )


class TimetableTemplateView(APIView):
    """View to download Excel template for Timetable import"""
    permission_classes = [AllowAny]
    
    def get(self, request):
        buffer = BytesIO()
        with pd.ExcelWriter(buffer, engine='openpyxl') as writer:
            # Instructions Sheet
            instructions = pd.DataFrame({
                'Field': ['day_of_week', 'start_time', 'end_time', 'subject', 'class_name', 'section', 'room', 'teacher_employee_no'],
                'Description': [
                    'Day names (e.g., Mon, Tue) - separate multiple with comma',
                    'Format: HH:MM AM/PM (12-hour)',
                    'Format: HH:MM AM/PM (12-hour)',
                    'Subject Name (e.g., Mathematics)',
                    'Exact Class Name (e.g., Class 10)',
                    'Exact Section (e.g., A)',
                    'Room Number (Optional)',
                    'Employee Number of the Teacher'
                ],
                'Required': ['Yes', 'Yes', 'Yes', 'Yes', 'Yes', 'Yes', 'No', 'Yes']
            })
            instructions.to_excel(writer, sheet_name='Instructions', index=False)
            
            # Data Template Sheet
            columns = ['day_of_week', 'start_time', 'end_time', 'subject', 'class_name', 'section', 'room', 'teacher_employee_no']
            df = pd.DataFrame(columns=columns)
            # Add sample row
            sample = pd.DataFrame([{
                'day_of_week': 'Mon, Wed, Fri',
                'start_time': '09:00 AM',
                'end_time': '10:00 AM',
                'subject': 'Mathematics',
                'class_name': 'Class 10',
                'section': 'A',
                'room': '101',
                'teacher_employee_no': 'EMP001'
            }])
            df = pd.concat([df, sample], ignore_index=True)
            df.to_excel(writer, sheet_name='Timetable_Data', index=False)
            
        buffer.seek(0)
        from django.http import HttpResponse
        response = HttpResponse(buffer.read(), content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
        response['Content-Disposition'] = 'attachment; filename=timetable_template.xlsx'
        return response

class TimetableImportView(APIView):
    """View to import Timetable from Excel"""
    permission_classes = [IsAuthenticated]
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser]
    
    def post(self, request):
        import logging
        logger = logging.getLogger(__name__)
        logger.error('DEBUG: Timetable Import POST started')
        
        file = request.FILES.get('file')
        if not file:
            logger.error('DEBUG: No file uploaded')
            return Response({'error': 'No file uploaded'}, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            df = pd.read_excel(file, sheet_name='Timetable_Data')
            logger.error(f'DEBUG: DataFrame read. Rows: {len(df)}')
            
            created_count = 0
            updated_count = 0
            errors = []
            
            # refined day mapping
            DAYS_MAP = {
                'mon': 0, 'monday': 0,
                'tue': 1, 'tuesday': 1,
                'wed': 2, 'wednesday': 2,
                'thu': 3, 'thursday': 3, 'thur': 3,
                'fri': 4, 'friday': 4,
                'sat': 5, 'saturday': 5,
                'sun': 6, 'sunday': 6
            }
            
            # Determine which teacher's data we're importing
            # Case 1: Teacher importing their own data (logged in as teacher)
            # Case 2: Management admin importing for a specific teacher (teacher_id in query params)
            
            teacher_id_param = request.query_params.get('teacher_id')
            logger.error(f'DEBUG IMPORT: teacher_id parameter = {teacher_id_param}')
            
            if teacher_id_param:
                # Management admin is importing for a specific teacher
                allowed_teacher_id = teacher_id_param
                import_context = f"teacher {allowed_teacher_id}"
                logger.error(f'DEBUG IMPORT: Using teacher_id from parameter: {allowed_teacher_id}')
            else:
                # Teacher is importing their own data
                try:
                    logged_in_teacher = Teacher.objects.get(user=request.user)
                    allowed_teacher_id = logged_in_teacher.employee_no
                    import_context = "your own teacher ID"
                    logger.error(f'DEBUG IMPORT: Using logged-in teacher: {allowed_teacher_id}')
                except Teacher.DoesNotExist:
                    logger.error('DEBUG IMPORT: No teacher found for user')
                    return Response(
                        {'error': 'You must be logged in as a teacher or provide a teacher_id parameter'},
                        status=status.HTTP_403_FORBIDDEN
                    )
            
            for index, row in df.iterrows():
                try:
                    # Validate mandatory fields
                    if pd.isna(row['class_name']) or pd.isna(row['section']):
                        errors.append(f"Row {index+2}: Missing Class or Section")
                        continue

                    # Find Teacher First (to get school_id context)
                    teacher = None
                    if not pd.isna(row['teacher_employee_no']):
                        teacher_employee_no = str(row['teacher_employee_no']).strip()
                        logger.error(f'DEBUG IMPORT Row {index+2}: Found teacher_employee_no in Excel: {teacher_employee_no}')
                        
                        # SECURITY CHECK: Ensure the teacher_id in Excel matches the allowed teacher
                        if teacher_employee_no != allowed_teacher_id:
                            error_msg = (
                                f"Row {index+2}: You can only import data for {import_context} ({allowed_teacher_id}). "
                                f"Found '{teacher_employee_no}' in the file."
                            )
                            logger.error(f'DEBUG IMPORT VALIDATION FAILED: {error_msg}')
                            errors.append(error_msg)
                            continue
                        
                        logger.error(f'DEBUG IMPORT Row {index+2}: Validation passed, teacher_id matches')
                        teacher = Teacher.objects.filter(employee_no=teacher_employee_no).first()
                        if not teacher:
                            errors.append(f"Row {index+2}: Teacher with ID '{teacher_employee_no}' not found")
                            continue
                    
                    if not teacher:
                         errors.append(f"Row {index+2}: Teacher is required")
                         continue

                    # Find Class matched to Teacher's School
                    class_name = str(row['class_name']).strip()
                    section = str(row['section']).strip()
                    
                    class_obj = Class.objects.filter(
                        name__iexact=class_name, 
                        section__iexact=section,
                        school_id=teacher.school_id
                    ).first()
                    
                    # Fallback: Try removing "Class " or "Grade " prefix
                    if not class_obj:
                        cleaned_name = class_name.lower().replace('class ', '').replace('grade ', '').strip()
                        class_obj = Class.objects.filter(
                            name__iexact=cleaned_name, 
                            section__iexact=section,
                            school_id=teacher.school_id
                        ).first()
                    
                    if not class_obj:
                        errors.append(f"Row {index+2}: Class '{row['class_name']} {row['section']}' not found in teacher's school ({teacher.school_id})")
                        continue
                    
                    # Parse Days (handle multiple comma-separated)
                    raw_days_str = str(row['day_of_week'])
                    days_to_create = []
                    
                    # check if integer or single digit string
                    if isinstance(row['day_of_week'], int) or (raw_days_str.isdigit() and len(raw_days_str) == 1):
                         days_to_create.append(int(row['day_of_week']))
                    else:
                        # Split by comma
                        raw_parts = [p.strip().lower() for p in raw_days_str.split(',')]
                        for part in raw_parts:
                            day_val = DAYS_MAP.get(part)
                            if day_val is not None:
                                days_to_create.append(day_val)
                            else:
                                # Try as int fallback for each part
                                try:
                                    d = int(part)
                                    if 0 <= d <= 6:
                                        days_to_create.append(d)
                                except:
                                    pass

                    if not days_to_create:
                        errors.append(f"Row {index+2}: Invalid day format '{row['day_of_week']}'. Use Mon, Tue (comma separated).")
                        continue

                    # Create or Update Timetable Entry for each day
                    for day_val in days_to_create:
                        try:
                            # Parse times once
                            start_time = pd.to_datetime(str(row['start_time'])).time()
                            end_time = pd.to_datetime(str(row['end_time'])).time()
                            
                            # CHECK FOR OVERLAPPING TIME RANGES
                            # Two time ranges overlap if:
                            # (start1 < end2) AND (end1 > start2)
                            # We need to check all existing entries for this teacher on this day
                            
                            overlapping_entries = Timetable.objects.filter(
                                teacher=teacher,
                                day_of_week=day_val
                            )
                            
                            logger.error(f'DEBUG IMPORT Row {index+2} Day {day_val}: Found {overlapping_entries.count()} existing entries to check for overlap')
                            
                            conflict_found = False
                            conflicting_entry = None
                            
                            for existing in overlapping_entries:
                                logger.error(f'DEBUG IMPORT: Checking overlap - Existing: {existing.start_time}-{existing.end_time}, New: {start_time}-{end_time}')
                                # Check if time ranges overlap
                                # New entry: start_time to end_time
                                # Existing: existing.start_time to existing.end_time
                                
                                # Convert to comparable format (datetime for comparison)
                                from datetime import datetime, date
                                
                                # Use a dummy date for time comparison
                                dummy_date = date(2000, 1, 1)
                                new_start = datetime.combine(dummy_date, start_time)
                                new_end = datetime.combine(dummy_date, end_time)
                                existing_start = datetime.combine(dummy_date, existing.start_time)
                                existing_end = datetime.combine(dummy_date, existing.end_time)
                                
                                # Check for overlap: (start1 < end2) AND (end1 > start2)
                                if (new_start < existing_end) and (new_end > existing_start):
                                    conflict_found = True
                                    conflicting_entry = existing
                                    logger.error(f'DEBUG IMPORT: OVERLAP DETECTED!')
                                    break
                            
                            if conflict_found:
                                # Time ranges overlap
                                error_msg = (
                                    f"Row {index+2}: Time conflict detected! "
                                    f"Teacher {teacher.employee_no} already has a timetable entry on day {day_val} "
                                    f"from {conflicting_entry.start_time} to {conflicting_entry.end_time} "
                                    f"({conflicting_entry.subject}, Class: {conflicting_entry.class_obj.name if conflicting_entry.class_obj else 'N/A'}). "
                                    f"This overlaps with the new entry ({start_time} to {end_time}). "
                                    f"Cannot import overlapping entry."
                                )
                                logger.error(f'DEBUG IMPORT TIME OVERLAP: {error_msg}')
                                errors.append(error_msg)
                                continue
                            
                            # No conflict, create new entry
                            Timetable.objects.create(
                                class_obj=class_obj,
                                teacher=teacher,
                                day_of_week=day_val,
                                start_time=start_time,
                                end_time=end_time,
                                subject=row['subject'],
                                room=str(row['room']) if not pd.isna(row['room']) else '',
                                school_id=teacher.school_id,
                                school_name=getattr(teacher.school, 'school_name', None) if hasattr(teacher, 'school') else None
                            )
                            created_count += 1
                            logger.error(f'DEBUG IMPORT Row {index+2}: Created new entry for day {day_val}')
                            
                        except Exception as entry_error:
                            logger.error(f"Error processing entry for row {index+2}: {entry_error}", exc_info=True)
                            errors.append(f"Row {index+2}: {str(entry_error)}")
                        
                except Exception as e:
                    import traceback
                    logger.error(f'Row Error: {e}', exc_info=True)
                    errors.append(f"Row {index+2}: {str(e)}")
            
            logger.error(f"DEBUG PROCESSED: Created {created_count}, Updated {updated_count}")
            if errors:
                logger.error(f"DEBUG IMPORT ERRORS: {errors}")

            return Response({
                'message': f'Imported {created_count + updated_count} entries ({created_count} created, {updated_count} updated)',
                'errors': errors
            }, status=status.HTTP_201_CREATED if (created_count + updated_count) > 0 else status.HTTP_400_BAD_REQUEST)
            
        except Exception as e:
            logger.error(f"DEBUG IMPORT ERROR: {e}", exc_info=True)
            return Response({'error': str(e)}, status=status.HTTP_400_BAD_REQUEST)

