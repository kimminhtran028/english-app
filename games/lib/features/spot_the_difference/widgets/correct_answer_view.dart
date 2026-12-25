import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';
import '../model/spot_the_difference_model.dart';
import '../bloc/spot_the_difference_bloc.dart';
import '../bloc/spot_the_difference_event.dart';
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
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => context.read<SpotTheDifferenceBloc>().add(SpeakWord()),
          child: Container(
            width: scaler.w(56),
            height: scaler.w(56),
            decoration: const BoxDecoration(
              color: Color(0xFF5EBEFC),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.volume_up_rounded,
              color: Colors.white,
              size: scaler.s(28),
            ),
          ),
        ),
        SizedBox(height: scaler.h(24)),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: scaler.w(220),
              height: scaler.w(220),
              decoration: BoxDecoration(
                color: const Color(0xFF3DC485),
                borderRadius: BorderRadius.circular(scaler.r(32)),
                border: Border.all(
                  color: const Color(0xFF3DC485),
                  width: scaler.s(4),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                selectedOption.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: scaler.f(80),
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1,
                ),
              ),
            ),
            Positioned(
              top: scaler.h(10),
              left: scaler.w(10),
              child: Lottie.asset(
                'assets/animations/correct.json',
                repeat: true,
              ),
            ),
          ],
        ),
        SizedBox(height: scaler.h(24)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/success-checked.png',
              width: scaler.w(30),
              height: scaler.h(30),
            ),
            SizedBox(width: scaler.w(12)),
            Text(
              'Correct!',
              style: TextStyle(
                fontSize: scaler.f(32),
                fontWeight: FontWeight.bold,
                color: const Color(0xFF12B76A),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
