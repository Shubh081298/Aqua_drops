/// Simple map-based i18n for the three supported locales.
///
/// Usage:  AppStrings.t(lang, 'signIn')
/// Keys defined here cover the login screen and shared labels.
class AppStrings {
  AppStrings._();

  static const _en = <String, String>{
    'signIn':              'Sign in',
    'signInTitle':         'Sign in to your account',
    'emailAddress':        'Email address',
    'password':            'Password',
    'forgotPassword':      'Forgot password?',
    'emailRequired':       'Email is required',
    'emailInvalid':        'Enter a valid email',
    'passwordRequired':    'Password is required',
    'passwordMinLength':   'Minimum 6 characters',
    'resetPassword':       'Reset Password',
    'resetHint':           'Enter your registered email and we\'ll send a reset link.',
    'cancel':              'Cancel',
    'sendLink':            'Send Link',
    'roleAuto':            'Your role is detected automatically',
    'admin':               'Admin',
    'owner':               'Owner',
    'resetSent':           'Reset email sent — check your inbox.',
    'resetFailed':         'Failed to send reset email.',
  };

  static const _mr = <String, String>{
    'signIn':              'साइन इन करा',
    'signInTitle':         'तुमच्या खात्यात साइन इन करा',
    'emailAddress':        'ईमेल पत्ता',
    'password':            'पासवर्ड',
    'forgotPassword':      'पासवर्ड विसरलात?',
    'emailRequired':       'ईमेल आवश्यक आहे',
    'emailInvalid':        'वैध ईमेल प्रविष्ट करा',
    'passwordRequired':    'पासवर्ड आवश्यक आहे',
    'passwordMinLength':   'किमान ६ वर्ण',
    'resetPassword':       'पासवर्ड रीसेट करा',
    'resetHint':           'तुमचा नोंदणीकृत ईमेल प्रविष्ट करा आणि आम्ही रीसेट लिंक पाठवू.',
    'cancel':              'रद्द करा',
    'sendLink':            'लिंक पाठवा',
    'roleAuto':            'तुमची भूमिका आपोआप ओळखली जाते',
    'admin':               'प्रशासक',
    'owner':               'मालक',
    'resetSent':           'रीसेट ईमेल पाठवला — तुमचा इनबॉक्स तपासा.',
    'resetFailed':         'रीसेट ईमेल पाठवण्यात अयशस्वी.',
  };

  static const _hi = <String, String>{
    'signIn':              'साइन इन करें',
    'signInTitle':         'अपने खाते में साइन इन करें',
    'emailAddress':        'ईमेल पता',
    'password':            'पासवर्ड',
    'forgotPassword':      'पासवर्ड भूल गए?',
    'emailRequired':       'ईमेल आवश्यक है',
    'emailInvalid':        'वैध ईमेल दर्ज करें',
    'passwordRequired':    'पासवर्ड आवश्यक है',
    'passwordMinLength':   'न्यूनतम 6 अक्षर',
    'resetPassword':       'पासवर्ड रीसेट करें',
    'resetHint':           'अपना पंजीकृत ईमेल दर्ज करें और हम रीसेट लिंक भेजेंगे।',
    'cancel':              'रद्द करें',
    'sendLink':            'लिंक भेजें',
    'roleAuto':            'आपकी भूमिका स्वतः पहचानी जाती है',
    'admin':               'एडमिन',
    'owner':               'मालिक',
    'resetSent':           'रीसेट ईमेल भेजा गया — अपना इनबॉक्स देखें।',
    'resetFailed':         'रीसेट ईमेल भेजने में विफल।',
  };

  static const _tables = <String, Map<String, String>>{
    'EN':     _en,
    'मराठी':  _mr,
    'हिन्दी': _hi,
  };

  /// Returns the translated string for [key] in [lang].
  /// Falls back to English if the key or language is missing.
  static String t(String lang, String key) =>
      _tables[lang]?[key] ?? _en[key] ?? key;
}
