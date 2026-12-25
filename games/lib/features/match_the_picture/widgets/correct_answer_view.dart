import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/web/net_image.dart';
import 'package:lottie/lottie.dart';
import '../model/match_the_picture_model.dart';
import 'package:mingo_games/widgets/phonetic_speaker.dart';
import '../bloc/match_the_picture_bloc.dart';
import '../bloc/match_the_picture_event.dart';
import 'package:mingo_games/utils/screen_scaler.dart';

class CorrectAnswerView extends StatelessWidget {
  final WordQuestion question;
  final AnswerOption selectedOption;

  const CorrectAnswerView({
    super.key,
    required this.question,
    required this.selectedOption,
  });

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
                  context.read<MatchThePictureBloc>().add(SpeakWord());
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
                borderRadius: BorderRadius.circular(scaler.r(32)),
                border: Border.all(
                  color: const Color(0xFF12B76A),
                  width: scaler.s(4),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(scaler.r(28)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: scaler.s(20),
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(scaler.r(28)),
                      child: CachedNetworkImage(
                        imageUrl: selectedOption.imagePath,
                        fit: BoxFit.cover,
                        errorWidget:
                            (context, url, error) =>
                                const Icon(Icons.error, color: Colors.orange),
                      ),
                    ),
                  ),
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
}
