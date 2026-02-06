class Curriculum {
  final int id;
  final String? schoolId;
  final String? schoolName;
  final DateTime? date;
  final String subject;
  final String topicCovered;
  final String classSection;
  final String? homeworkAssigned;
  final String? remarks;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Curriculum({
    required this.id,
    this.schoolId,
    this.schoolName,
    this.date,
    required this.subject,
    required this.topicCovered,
    required this.classSection,
    this.homeworkAssigned,
    this.remarks,
    this.createdAt,
    this.updatedAt,
  });

  factory Curriculum.fromJson(Map<String, dynamic> json) {
    return Curriculum(
      id: json['id'],
      schoolId: json['school_id'],
      schoolName: json['school_name'],
      date: json['date'] != null ? DateTime.parse(json['date']) : null,
      subject: json['subject'] ?? '',
      topicCovered: json['topic_covered'] ?? '',
      classSection: json['class_section'] ?? '',
      homeworkAssigned: json['homework_assigned'],
      remarks: json['remarks'],
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : null,
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'school_id': schoolId,
      'school_name': schoolName,
      'date': date?.toIso8601String().split('T')[0], // SEND ONLY DATE PART YYYY-MM-DD
      'subject': subject,
      'topic_covered': topicCovered,
      'class_section': classSection,
      'homework_assigned': homeworkAssigned,
      'remarks': remarks,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}
