import 'package:flutter/material.dart';
import 'package:mingo_games/web/net_image.dart';
import '../model/match_the_shadow_model.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/match_the_shadow_bloc.dart';
import '../bloc/match_the_shadow_event.dart';
import 'package:mingo_games/widgets/phonetic_speaker.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class ShadowCorrectAnswerView extends StatelessWidget {
  final WordQuestion question;

  const ShadowCorrectAnswerView({super.key, required this.question});

  @override
  Widget build(BuildContext context) {
    final scaler = ScreenScaler(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        SizedBox(
          width: scaler.w(280),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  question.word,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: scaler.f(80),
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2E2E2E),
                  ),
                ),
              ),
              SizedBox(height: scaler.h(10)),
              PhoneticSpeaker(
                phonetic: question.phonetic,
                onTap: () {
                  context.read<MatchTheShadowBloc>().add(SpeakWord());
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: Container(
              height: scaler.h(280),
              width: scaler.w(280),
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFF12B76A),
                  width: scaler.s(4),
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _buildQuestionImage(context),
                  Positioned(
                    top: scaler.h(20),
                    left: scaler.w(10),
                    child: Lottie.asset(
                      'assets/animations/correct.json',
                      repeat: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionImage(BuildContext context) {
    final scaler = ScreenScaler(context);
    final correctAnswer = question.answers.firstWhere((a) => a.isCorrect);
    final path = correctAnswer.imagePath;
    Widget child;
    if (path.startsWith('http')) {
      child = CachedNetworkImage(
        imageUrl: path,
        fit: BoxFit.contain,
        errorWidget:
            (context, url, error) =>
                const Icon(Icons.error, color: Colors.orange),
      );
    } else {
      child = Image.asset(
        path,
        fit: BoxFit.contain,
        errorBuilder:
            (context, error, stackTrace) =>
                const Icon(Icons.error, color: Colors.orange),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: scaler.s(20),
            offset: const Offset(0, 0),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(24), child: child),
    );
  }
}
