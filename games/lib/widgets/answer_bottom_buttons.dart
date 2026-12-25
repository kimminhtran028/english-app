import 'package:flutter/material.dart';
import 'package:mingo_games/widgets/custom_button.dart';

class AnswerBottomButtons<AnswerStatusT> extends StatelessWidget {
  final AnswerStatusT answerStatus;
  final VoidCallback? onNextQuestion;

  final bool Function(AnswerStatusT) isCorrect;
  final bool Function(AnswerStatusT) isWrong;

  const AnswerBottomButtons({
    super.key,
    required this.answerStatus,
    required this.isCorrect,
    required this.isWrong,
    this.onNextQuestion,
  });

  @override
  Widget build(BuildContext context) {
    if (isCorrect(answerStatus)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          width: double.infinity,
          child: CustomButton(
            onPressed: onNextQuestion,
            imagePath: 'assets/images/UFO.svg',
            label: 'Next',
          ),
        ),
      );
    }

    if (isWrong(answerStatus)) {
      return const SizedBox(height: 70);
    }

    return const SizedBox(height: 70);
  }
}

