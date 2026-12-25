import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mingo_games/features/game_p2/repository/game_p2_repository.dart';
import 'game_p2_event.dart';
import 'game_p2_state.dart';
import 'package:mingo_games/core/logging/logger_service.dart';

class GameP2Bloc extends Bloc<GameP2Event, GameP2State> {
  final GameP2Repository _repository = GameP2Repository();

  GameP2Bloc() : super(GameP2Loading()) {
    on<LoadGameP2>(_onLoad);
  }

  Future<void> _onLoad(LoadGameP2 event, Emitter<GameP2State> emit) async {
    try {
      emit(GameP2Loading());

      String? backgroundImage;
      List<Map<String, dynamic>> items = [];

      // Check if we're in mix mode with gameData
      if (event.gameData != null) {
        // Mix mode: use provided gameData
        final content = event.gameData!['content'] as Map<String, dynamic>?;

        if (content != null) {
          // Extract background image (handle typo in API with colon)
          backgroundImage =
              content['backgroundImage:']?.toString() ??
              content['backgroundImage']?.toString();

          // Extract items array
          final itemsArray = content['items'] as List<dynamic>? ?? [];
          items =
              itemsArray.take(4).map((item) {
                final itemMap = item as Map<String, dynamic>;
                final text = itemMap['text']?.toString() ?? '';

                // Keep the original format for GameP2
                return {
                  'gameItemId': event.gameData!['gameItemId'] ?? 0,
                  'gameId': event.gameData!['gameId'] ?? 0,
                  'gameLessonId': event.gameData!['gameLessonId'],
                  'name': event.gameData!['name'],
                  'content': {
                    'text': text,
                    'text1': itemMap['text1'],
                    'text2': itemMap['text2'],
                    'image': itemMap['image'],
                    'audio': itemMap['audio'],
                    'audio1': itemMap['audio1'],
                    'audio2': itemMap['audio2'],
                  },
                };
              }).toList();
        }
      } else {
        // Standalone mode: fetch from API (using same API as Say The Word)
        final response = await _repository.getGameP2Items();

        backgroundImage = response.backgroundImage;

        // Keep the original format for GameP2
        items =
            response.items.take(4).map((item) {
              return {
                'gameItemId': item.gameItemId,
                'gameId': item.gameId,
                'gameLessonId': item.gameLessonId,
                'name': item.name,
                'content': {
                  'text': item.data.text,
                  'text1': item.data.text1,
                  'text2': item.data.text2,
                  'image': item.data.image,
                  'audio': item.data.audio,
                  'audio1': item.data.audio1,
                  'audio2': item.data.audio2,
                },
              };
            }).toList();
      }

      emit(
        GameP2Loaded(
          gameData: event.gameData,
          items: items,
          backgroundImage: backgroundImage,
        ),
      );
    } catch (e, stack) {
      LoggerService.instance.logError(
        e,
        stack,
        reason: 'Error in game_p2_bloc',
      );
      emit(GameP2Error('Failed to load game data: ${e.toString()}'));
    }
  }
}
