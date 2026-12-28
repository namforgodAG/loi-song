import 'package:flutter/foundation.dart';

@immutable
class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.category,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.reference,
    required this.explanation,
  });

  final String id;
  final String category; // Cựu Ước / Tân Ước
  final String question;
  final List<String> options;
  final int correctIndex;
  final String reference;
  final String explanation;
}

/// Bộ câu hỏi Đố Kinh Thánh mẫu (tiếng Việt, có câu gốc và giải thích khích lệ).
abstract final class BibleQuizData {
  static const List<String> categories = ['Tất cả', 'Cựu Ước', 'Tân Ước'];

  static const List<QuizQuestion> questions = [
    QuizQuestion(
      id: 'q1',
      category: 'Cựu Ước',
      question:
          'Trong Thi Thiên 23, tác giả ví Đức Giê-hô-va là Đấng nào?',
      options: [
        'Người thợ gốm',
        'Đấng chăn giữ',
        'Người canh thành',
        'Người gieo giống',
      ],
      correctIndex: 1,
      reference: 'Thi Thiên 23:1',
      explanation:
          '“Đức Giê-hô-va là Đấng chăn giữ tôi; tôi sẽ chẳng thiếu thốn gì.”',
    ),
    QuizQuestion(
      id: 'q2',
      category: 'Cựu Ước',
      question: 'Ai là người đóng con tàu lớn theo mạng lịnh Chúa?',
      options: ['Áp-ra-ham', 'Môi-se', 'Nô-ê', 'Đa-vít'],
      correctIndex: 2,
      reference: 'Sáng Thế Ký 6:13–22',
      explanation: 'Nô-ê vâng lời Chúa đóng tàu để bảo toàn gia đình mình.',
    ),
    QuizQuestion(
      id: 'q3',
      category: 'Cựu Ước',
      question: 'Lời Chúa được ví như điều gì trong Thi Thiên 119:105?',
      options: [
        'Ngọn đèn và ánh sáng',
        'Bờ tường đá vững chắc',
        'Dòng sông chảy xiết',
        'Cây cầu bắc qua suối',
      ],
      correctIndex: 0,
      reference: 'Thi Thiên 119:105',
      explanation:
          '“Lời Chúa là ngọn đèn cho chân tôi, ánh sáng cho đường lối tôi.”',
    ),
    QuizQuestion(
      id: 'q4',
      category: 'Tân Ước',
      question: 'Phép lạ đầu tiên Chúa Giê-su thực hiện diễn ra ở đâu?',
      options: ['Bết-lê-hem', 'Ca-na xứ Ga-li-lê', 'Giê-ru-sa-lem', 'Na-xa-rét'],
      correctIndex: 1,
      reference: 'Giăng 2:1–11',
      explanation: 'Chúa Giê-su hóa nước thành rượu ngon tại tiệc cưới Ca-na.',
    ),
    QuizQuestion(
      id: 'q5',
      category: 'Tân Ước',
      question:
          'Theo Ga-la-ti 5:22, bông trái đầu tiên của Thánh Linh được nhắc đến là gì?',
      options: ['Bình an', 'Nhịn nhục', 'Yêu thương', 'Hiền lành'],
      correctIndex: 2,
      reference: 'Ga-la-ti 5:22',
      explanation:
          '“Nhưng trái của Thánh Linh ấy là lòng yêu thương, sự vui mừng, bình an...”',
    ),
    QuizQuestion(
      id: 'q6',
      category: 'Tân Ước',
      question:
          'Câu “Hỡi những kẻ mệt mỏi và gánh nặng, hãy đến cùng ta” nằm ở sách nào?',
      options: ['Mác', 'Ma-thi-ơ', 'Lu-ca', 'Rô-ma'],
      correctIndex: 1,
      reference: 'Ma-thi-ơ 11:28',
      explanation: 'Lời mời gọi đầy ân điển và sự yên nghỉ của Chúa Giê-su.',
    ),
    QuizQuestion(
      id: 'q7',
      category: 'Cựu Ước',
      question: 'Vua Đa-vít trước khi làm vua từng làm công việc gì?',
      options: ['Đánh cá', 'Chăn chiên', 'Thợ mộc', 'Thu thuế'],
      correctIndex: 1,
      reference: '1 Sa-mu-ên 16:11',
      explanation: 'Đa-vít là cậu út trong nhà Gie-sê, chuyên chăn bầy chiên.',
    ),
    QuizQuestion(
      id: 'q8',
      category: 'Tân Ước',
      question: 'Trong Bài giảng trên núi, Chúa gọi ai là “con Đức Chúa Trời”?',
      options: [
        'Người giàu có',
        'Người làm cho người hòa thuận',
        'Người biết nhiều luật lệ',
        'Người mạnh khỏe',
      ],
      correctIndex: 1,
      reference: 'Ma-thi-ơ 5:9',
      explanation:
          '“Phước cho những kẻ làm cho người hòa thuận, vì sẽ được gọi là con Đức Chúa Trời.”',
    ),
  ];

  static List<QuizQuestion> filterByCategory(String category) {
    if (category == 'Tất cả') return questions;
    return questions.where((q) => q.category == category).toList();
  }
}
