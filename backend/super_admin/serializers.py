"""
Serializers for super_admin app
"""
from rest_framework import serializers
from .models import School, SchoolStats, Activity, SupportTicket, TicketReply, TicketAttachment
from main_login.serializers import UserSerializer


class SchoolStatsSerializer(serializers.ModelSerializer):
    """Serializer for School Statistics"""
    # Real-time counts calculated from database
    total_students = serializers.SerializerMethodField()
    total_teachers = serializers.SerializerMethodField()
    total_buses = serializers.SerializerMethodField()
    
    class Meta:
        model = SchoolStats
        fields = ['total_students', 'total_teachers', 'total_buses', 'total_revenue', 'updated_at']
    
    def get_total_students(self, obj):
        """Get real-time student count from database"""
        try:
            if obj and hasattr(obj, 'school') and obj.school:
                return obj.school.students.count()
        except Exception:
            pass
        return 0
    
    def get_total_teachers(self, obj):
        """Get real-time teacher count from database"""
        try:
            if obj and hasattr(obj, 'school') and obj.school:
                from management_admin.models import Teacher
                return Teacher.objects.filter(school_id=obj.school.school_id).count()
        except Exception:
            pass
        return 0
    
    def get_total_buses(self, obj):
        """Get real-time bus count from database"""
        try:
            if obj and hasattr(obj, 'school') and obj.school:
                return obj.school.buses.count()
        except Exception:
            pass
        return 0


class SchoolSerializer(serializers.ModelSerializer):
    """Serializer for School model"""
    stats = serializers.SerializerMethodField()
    dashboard_summary = serializers.SerializerMethodField()
    generated_password = serializers.SerializerMethodField()
    user_id = serializers.UUIDField(source='user.user_id', read_only=True)
    username = serializers.CharField(source='user.username', read_only=True)
    logo_url = serializers.SerializerMethodField()
    
    class Meta:
        model = School
        fields = [
            'school_id', 'school_name', 'location', 'statecode', 'districtcode', 'registration_number',
            'email', 'phone', 'alternate_phone', 'address', 'principal_name', 'established_year', 'status',
            'license_expiry', 'logo', 'logo_url', 'user', 'user_id', 'username', 'stats', 'dashboard_summary',
            'generated_password', 'created_at', 'updated_at'
        ]
        read_only_fields = ['school_id', 'user', 'user_id', 'username', 'created_at', 'updated_at', 'logo_url']
    
    def validate(self, data):
        """Validate that required fields for school_id generation are provided"""
        # Only validate on create (when school_id is not set)
        if not self.instance:  # This is a create operation
            statecode = data.get('statecode', '').strip() if data.get('statecode') else ''
            districtcode = data.get('districtcode', '').strip() if data.get('districtcode') else ''
            registration_number = data.get('registration_number', '').strip() if data.get('registration_number') else ''
            
            if not statecode:
                raise serializers.ValidationError({'statecode': 'State code is required to generate school_id'})
            if not districtcode:
                raise serializers.ValidationError({'districtcode': 'District code is required to generate school_id'})
            if not registration_number:
                raise serializers.ValidationError({'registration_number': 'Registration number is required to generate school_id'})
        
        return data
    
    def get_stats(self, obj):
        """Get or create SchoolStats and serialize it"""
        try:
            stats, created = SchoolStats.objects.get_or_create(school=obj)
            return SchoolStatsSerializer(stats).data
        except Exception:
            # Return default stats if there's an error
            return {
                'total_students': 0,
                'total_teachers': 0,
                'total_buses': 0,
                'total_revenue': '0.00',
                'updated_at': None
            }
    
    def get_dashboard_summary(self, obj):
        """Aggregate dashboard data from management_admin app"""
        try:
            from management_admin.models import (
                Department, NewAdmission, Fee, Event, Award, 
                CampusFeature, PushNotificationLog, Activity, Bus,
                Gallery, Examination_management, RTIDocument, DashboardStats
            )
            from teacher.models import Class
            from django.db.models import Avg, Max
            from django.utils import timezone
            
            # 1. Departments
            departments = Department.objects.filter(school=obj).values('name', 'code')
            
            # 2. Admissions
            admissions = NewAdmission.objects.filter(school_id=obj.school_id)
            admission_summary = {
                'status': None, # Remove dummy 'OPEN'
                'academic_year': None, # Remove dummy '2025-2026'
                'application_deadline': None, # Remove dummy 'Dec 31, 2024'
                'entrance_exam': None, # Remove dummy 'Jan 15, 2025'
                'total_applications': admissions.count(),
                'pending': admissions.filter(status='Pending').count()
            }
            
            # 3. Fee Structure (Aggregated from real Fee model)
            fee_data = Fee.objects.filter(school_id=obj.school_id).values('applying_class').annotate(
                avg_fee=Avg('total_amount'),
                max_fee=Max('total_amount')
            )
            fee_summary = []
            for item in fee_data:
                fee_summary.append({
                    'grade': item['applying_class'] or 'General',
                    'amount': f"₹{int(item['max_fee']):,}" if item['max_fee'] else 'N/A'
                })
            
            if not fee_summary:
                fee_summary = [
                    {'grade': 'Primary (1-5)', 'amount': 'Contact Admin'},
                    {'grade': 'Middle (6-8)', 'amount': 'Contact Admin'},
                    {'grade': 'High (9-12)', 'amount': 'Contact Admin'},
                ]
            
            # 4. Events
            events = Event.objects.filter(school_id=obj.school_id).order_by('start_datetime')[:5]
            event_list = []
            for e in events:
                event_list.append({
                    'title': e.name,
                    'date': e.start_datetime.strftime('%b %d, %Y') if e.start_datetime else 'TBD',
                    'location': e.location or 'Main Hall',
                    'description': e.description or 'No description available.'
                })
            
            # 5. Awards
            awards = Award.objects.filter(school_id=obj.school_id).order_by('-date')[:3]
            award_list = []
            for a in awards:
                award_list.append({
                    'title': a.title,
                    'organization': a.presented_by or 'National Board',
                    'year': a.date.year if a.date else 2024
                })
                
            # 6. Campus Life / Features
            features = CampusFeature.objects.filter(school=obj).values('name', 'category', 'description')
            campus_description = "Our campus features modern facilities designed for holistic development."
            if features.exists():
                names = [f['name'] for f in features[:3]]
                campus_description = f"Experience our state-of-the-art facilities including {', '.join(names)} and more."

            # 7. Notifications
            notifications = PushNotificationLog.objects.filter(school_id=obj.school_id).order_by('-created_at')[:5]
            notif_list = []
            for n in notifications:
                notif_list.append({
                    'title': n.title,
                    'description': n.body[:100] + ('...' if len(n.body) > 100 else ''),
                    'date': n.created_at.strftime('%b %d, %I:%M %p'),
                    'priority': 'normal'
                })

            # 8. Bus Routes
            busses = Bus.objects.filter(school=obj).values('route_name', 'bus_number', 'driver_name', 'start_location', 'end_location')[:5]
            bus_routes = []
            for b in busses:
                bus_routes.append({
                    'route': b['route_name'] or f"Route {b['bus_number']}",
                    'details': f"Bus: {b['bus_number']} | Driver: {b['driver_name']}",
                    'start_location': b.get('start_location') or 'School',
                    'end_location': b.get('end_location') or 'To Be Decided'
                })

            # 9. Activities / Extracurriculars
            activities = Activity.objects.filter(school=obj).values('name', 'category', 'description', 'schedule')[:6]
            activity_list = []
            for a in activities:
                activity_list.append({
                    'name': a['name'],
                    'category': a['category'],
                    'description': a['description'] or 'No description provided.',
                    'schedule': a['schedule'] or 'Schedule TBD'
                })

            # 10. Photo Gallery
            galleries = Gallery.objects.filter(school_id=obj.school_id).order_by('-date')[:5]
            gallery_data = []
            for g in galleries:
                first_image = g.images.first()
                gallery_data.append({
                    'title': g.title,
                    'image_url': first_image.image.url if first_image and first_image.image else None,
                    'date': g.date.strftime('%b %d, %Y') if g.date else ''
                })

            # 11. Upcoming Exams
            upcoming_exams = Examination_management.objects.filter(
                school_id=obj.school_id, 
                Exam_Date__gte=timezone.now()
            ).order_by('Exam_Date')[:3]
            exam_list = []
            for ex in upcoming_exams:
                exam_list.append({
                    'title': ex.Exam_Title,
                    'date': ex.Exam_Date.strftime('%b %d, %Y'),
                    'subject': ex.Exam_Subject
                })

            # 12. RTI Compliance / Documents
            # RTIDocument model only has 'id' field, no school_id or other fields
            rti_docs = []
            try:
                # If RTIDocument schema is updated in future, this can be expanded
                pass
            except Exception:
                pass
            
            # 13. Advanced Stats (Academic Year & Depts)
            stats = DashboardStats.objects.filter(school=obj).first()
            dept_count = Department.objects.filter(school=obj).count()
            
            acad_year = "2025-26"
            if Class:
                latest_class = Class.objects.filter(school_id=obj.school_id).order_by('-created_at').first()
                if latest_class:
                    acad_year = latest_class.academic_year

            return {
                'departments': list(departments),
                'total_departments': dept_count,
                'admissions': admission_summary,
                'fee_structure': fee_summary,
                'upcoming_events': event_list,
                'upcoming_exams': exam_list,
                'academic_year': acad_year,
                'awards': award_list,
                'notifications': notif_list,
                'bus_routes': bus_routes,
                'extracurriculars': activity_list,
                'photo_gallery': gallery_data,
                'campus_life': {
                    'description': campus_description,
                    'features': list(features)
                },
                'rti_compliance': {
                    'officer': 'Compliance Officer',
                    'contact': 'compliance@' + (obj.email.split('@')[1] if obj.email and '@' in obj.email else 'school.edu'),
                    'authority': obj.principal_name or 'The Principal',
                    'documents': list(rti_docs)
                }
            }
        except Exception as e:
            import logging
            import traceback
            logger = logging.getLogger(__name__)
            logger.error(f"Error in get_dashboard_summary for school {obj.school_id}: {str(e)}")
            logger.error(f"Traceback: {traceback.format_exc()}")
            return {'error': str(e), 'traceback': traceback.format_exc()}

    def get_generated_password(self, obj):
        """Get generated password from context (only available during creation)"""
        return self.context.get('generated_password', None)

    def get_logo_url(self, obj):
        """Get full URL for logo"""
        if obj.logo:
            request = self.context.get('request')
            if request:
                return request.build_absolute_uri(obj.logo.url)
            return obj.logo.url
        return None

    def update(self, instance, validated_data):
        """
        Override update to sync email changes to the linked User model
        """
        # Get the new email if it's being updated
        new_email = validated_data.get('email')
        
        # If email is being updated and it's different from the current one
        if new_email and instance.email != new_email:
            # Check if this email is already taken by another user
            # We exclude the current user associated with this school
            from main_login.models import User
            
            existing_user = User.objects.filter(email=new_email).exclude(pk=instance.user.pk if instance.user else None).first()
            if existing_user:
                raise serializers.ValidationError({'email': f'User with email {new_email} already exists.'})
            
            # Update the linked user's email if a user exists
            if instance.user:
                instance.user.email = new_email
                # We typically don't change the username as it might be used for login, 
                # but if the requirement is to keep them in sync, we could.
                # For now, we only update the email as requested.
                instance.user.save()
        
        # Proceed with normal school update
        return super().update(instance, validated_data)


class ActivitySerializer(serializers.ModelSerializer):
    """Serializer for Activity model"""
    user = UserSerializer(read_only=True)
    school_name = serializers.CharField(source='school.school_name', read_only=True)
    
    class Meta:
        model = Activity
        fields = [
            'id', 'user', 'school', 'school_name', 'activity_type',
            'description', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class TicketAttachmentSerializer(serializers.ModelSerializer):
    """Serializer for TicketAttachment model"""
    class Meta:
        model = TicketAttachment
        fields = ['id', 'file', 'created_at']


class TicketReplySerializer(serializers.ModelSerializer):
    """Serializer for TicketReply model"""
    sender_name = serializers.ReadOnlyField(source='sender.get_full_name')

    class Meta:
        model = TicketReply
        fields = [
            'id', 'ticket', 'sender', 'sender_name', 'sender_role',
            'message', 'attachment', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class SupportTicketSerializer(serializers.ModelSerializer):
    """Serializer for SupportTicket model"""
    school_name = serializers.ReadOnlyField(source='school.school_name')
    principal_name = serializers.ReadOnlyField(source='school.principal_name')
    school_email = serializers.ReadOnlyField(source='school.email')
    user_name = serializers.ReadOnlyField(source='user.get_full_name')
    replies = TicketReplySerializer(many=True, read_only=True)
    attachments = TicketAttachmentSerializer(many=True, read_only=True)

    class Meta:
        model = SupportTicket
        fields = '__all__'
        read_only_fields = ['ticket_id', 'school', 'created_at', 'updated_at']

