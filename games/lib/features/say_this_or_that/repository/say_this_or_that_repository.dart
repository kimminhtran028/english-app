import 'package:mingo_games/features/say_this_or_that/data/say_this_or_that_api.dart';
import 'package:mingo_games/features/say_this_or_that/model/say_this_or_that_model.dart';

class SayThisOrThatRepository {
  final SayThisOrThatApi _api = SayThisOrThatApi();

  Future<List<SayThisOrThatItem>> getItems() async {
    final response = await _api.getItems();
    return response.items;
  }
}
