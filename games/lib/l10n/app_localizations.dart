import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// Translation for my_profile
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get my_profile;

  /// Translation for your_liked_videos
  ///
  /// In en, this message translates to:
  /// **'Your liked videos'**
  String get your_liked_videos;

  /// Translation for no_video
  ///
  /// In en, this message translates to:
  /// **'No video'**
  String get no_video;

  /// Translation for privacy_policy
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacy_policy;

  /// Translation for log_out
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get log_out;

  /// Translation for loading
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// Translation for setting
  ///
  /// In en, this message translates to:
  /// **'Setting'**
  String get setting;

  /// Translation for change_password
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get change_password;

  /// Translation for good_to_see_you
  ///
  /// In en, this message translates to:
  /// **'Good to see you'**
  String get good_to_see_you;

  /// Translation for point
  ///
  /// In en, this message translates to:
  /// **'Point'**
  String get point;

  /// Translation for word_scramble
  ///
  /// In en, this message translates to:
  /// **'Word Scramble'**
  String get word_scramble;

  /// Translation for spot_the_difference
  ///
  /// In en, this message translates to:
  /// **'Spot The Difference'**
  String get spot_the_difference;

  /// Translation for match_the_picture
  ///
  /// In en, this message translates to:
  /// **'Match The Picture'**
  String get match_the_picture;

  /// Translation for translate_and_listen
  ///
  /// In en, this message translates to:
  /// **'Translate & Listen'**
  String get translate_and_listen;

  /// Translation for conversation
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get conversation;

  /// Translation for arrange_words
  ///
  /// In en, this message translates to:
  /// **'Arrange words'**
  String get arrange_words;

  /// Translation for memory
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memory;

  /// Translation for unscramble_letters_summary
  ///
  /// In en, this message translates to:
  /// **'Unscramble letters to match the picture below'**
  String get unscramble_letters_summary;

  /// Translation for choose_correct_picture_summary
  ///
  /// In en, this message translates to:
  /// **'Choose the almost correct picture'**
  String get choose_correct_picture_summary;

  /// Translation for match_picture_word_summary
  ///
  /// In en, this message translates to:
  /// **'Match the picture with the correct word'**
  String get match_picture_word_summary;

  /// Translation for translate_vietnamese_summary
  ///
  /// In en, this message translates to:
  /// **'Arrange Vietnamese words to translate English sentences'**
  String get translate_vietnamese_summary;

  /// Translation for network_error_title
  ///
  /// In en, this message translates to:
  /// **'Oops!'**
  String get network_error_title;

  /// Translation for network_error_message
  ///
  /// In en, this message translates to:
  /// **'We cannot connect to the server system. Please check your network connection and try again.'**
  String get network_error_message;

  /// Generic error message when login fails
  ///
  /// In en, this message translates to:
  /// **'Something went wrong, please try again later.'**
  String get auth_error_generic;

  /// Translation for ok
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Translation for word_scramble_title
  ///
  /// In en, this message translates to:
  /// **'WORD SCRAMBLE'**
  String get word_scramble_title;

  /// Translation for correct
  ///
  /// In en, this message translates to:
  /// **'Correct!'**
  String get correct;

  /// Translation for incorrect
  ///
  /// In en, this message translates to:
  /// **'Incorrect'**
  String get incorrect;

  /// Translation for skip
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// Translation for check_it
  ///
  /// In en, this message translates to:
  /// **'Check it'**
  String get check_it;

  /// Translation for try_again
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get try_again;

  /// Translation for next
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// Translation for translate
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translate;

  /// Translation for translate_into_vietnamese
  ///
  /// In en, this message translates to:
  /// **'Translate into Vietnamese'**
  String get translate_into_vietnamese;

  /// Translation for select_here
  ///
  /// In en, this message translates to:
  /// **'Select here'**
  String get select_here;

  /// Translation for match_the_picture_title
  ///
  /// In en, this message translates to:
  /// **'Match the picture'**
  String get match_the_picture_title;

  /// Translation for choose_picture_for_word
  ///
  /// In en, this message translates to:
  /// **'Choose the picture for given word'**
  String get choose_picture_for_word;

  /// Translation for spot_the_difference_title
  ///
  /// In en, this message translates to:
  /// **'Spot the Difference'**
  String get spot_the_difference_title;

  /// Translation for choose_almost_correct_picture
  ///
  /// In en, this message translates to:
  /// **'Choose the almost correct picture'**
  String get choose_almost_correct_picture;

  /// Translation for find_my_name_title
  ///
  /// In en, this message translates to:
  /// **'Find My Name'**
  String get find_my_name_title;

  /// Translation for choose_name_for_picture
  ///
  /// In en, this message translates to:
  /// **'Look at the picture and find the correct name'**
  String get choose_name_for_picture;

  /// Translation for count_items_and_choose_number
  ///
  /// In en, this message translates to:
  /// **'Count the items and choose the correct number.'**
  String get count_items_and_choose_number;

  /// Title for Mix Mode screen
  ///
  /// In en, this message translates to:
  /// **'Mix Mode'**
  String get mix_mode_title;

  /// Subtitle for Mix Mode screen
  ///
  /// In en, this message translates to:
  /// **'Play across multiple mini games with seamless transitions.'**
  String get mix_mode_description;

  /// Label above lesson selector
  ///
  /// In en, this message translates to:
  /// **'Lessons'**
  String get mix_mode_select_lesson;

  /// CTA button text
  ///
  /// In en, this message translates to:
  /// **'Play lesson'**
  String get mix_mode_play_button;

  /// Loading text for Mix Mode
  ///
  /// In en, this message translates to:
  /// **'Preparing your games...'**
  String get mix_mode_loading;

  /// Error title
  ///
  /// In en, this message translates to:
  /// **'We cannot load this lesson right now.'**
  String get mix_mode_error;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get mix_mode_retry;

  /// Completion message
  ///
  /// In en, this message translates to:
  /// **'Awesome! You completed this mix.'**
  String get mix_mode_completed;

  /// End lesson congratulations title
  ///
  /// In en, this message translates to:
  /// **'Yayyy!!! You made it!'**
  String get mix_mode_end_lesson_title;

  /// End lesson encouragement subtitle
  ///
  /// In en, this message translates to:
  /// **'Keep going! You are doing well! 🦩'**
  String get mix_mode_end_lesson_subtitle;

  /// End lesson continue button
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get mix_mode_end_lesson_button;

  /// Temporary instruction inside placeholder game surface
  ///
  /// In en, this message translates to:
  /// **'Tap Next to simulate finishing this game.'**
  String get mix_mode_placeholder_instruction;

  /// Error message when loading games list
  ///
  /// In en, this message translates to:
  /// **'Cannot load games list at this time.'**
  String get error_loading_games;

  /// Translation for retry
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @no_books.
  ///
  /// In en, this message translates to:
  /// **'No books available at the moment.'**
  String get no_books;

  /// No description provided for @no_units.
  ///
  /// In en, this message translates to:
  /// **'No units available for this book.'**
  String get no_units;

  /// No description provided for @no_lessons.
  ///
  /// In en, this message translates to:
  /// **'No lessons available for this unit.'**
  String get no_lessons;

  /// No description provided for @no_find_and_circle_items.
  ///
  /// In en, this message translates to:
  /// **'No find and circle puzzles available.'**
  String get no_find_and_circle_items;

  /// No description provided for @no_listen_and_circle_items.
  ///
  /// In en, this message translates to:
  /// **'No listen and circle items available.'**
  String get no_listen_and_circle_items;

  /// Chip label for lesson number
  ///
  /// In en, this message translates to:
  /// **'Lesson {lesson}'**
  String mix_mode_lesson_label(int lesson);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
