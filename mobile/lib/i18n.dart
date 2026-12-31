// Tamil support. Text without a Tamil entry is simply shown in English.
// To add or fix a Tamil word, edit the _ta list below (English on the left, Tamil on the right).
import 'package:flutter/material.dart' as m;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class I18n extends m.ChangeNotifier {
  I18n._();
  static final I18n instance = I18n._();
  static const _storage = FlutterSecureStorage();

  String code = 'en'; // 'en' or 'ta'
  bool get isTamil => code == 'ta';

  Future<void> load() async {
    try {
      final saved = await _storage.read(key: 'lang');
      if (saved == 'ta' || saved == 'en') code = saved!;
    } catch (_) {}
  }

  Future<void> setLanguage(String value) async {
    if (value == code) return;
    code = value;
    try {
      await _storage.write(key: 'lang', value: value);
    } catch (_) {}
    notifyListeners();
  }

  String t(String s) {
    if (code != 'ta' || s.isEmpty) return s;
    final direct = _ta[s];
    if (direct != null) return direct;
    if (s.contains('\n')) return s.split('\n').map(t).join('\n');
    for (final (re, template) in _patterns) {
      final match = re.firstMatch(s);
      if (match != null) {
        return template.replaceAllMapped(RegExp(r'\{(\d)\}'), (x) => match.group(int.parse(x.group(1)!)) ?? '');
      }
    }
    return s;
  }
}

/// Translate a fixed piece of text.
String tr(String s) => I18n.instance.t(s);

/// Drop-in replacement for the normal Text widget that translates its text.
class Text extends m.StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
    this.semanticsLabel,
  });

  final String data;
  final m.TextStyle? style;
  final m.TextAlign? textAlign;
  final m.TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;
  final String? semanticsLabel;

  @override
  m.Widget build(m.BuildContext context) => m.Text(
        I18n.instance.t(data),
        style: style,
        textAlign: textAlign,
        overflow: overflow,
        maxLines: maxLines,
        softWrap: softWrap,
        semanticsLabel: semanticsLabel,
      );
}

/// English / Tamil switch.
class LanguageSwitch extends m.StatelessWidget {
  const LanguageSwitch({super.key, this.onDark = false});
  final bool onDark;

  @override
  m.Widget build(m.BuildContext context) {
    return m.ListenableBuilder(
      listenable: I18n.instance,
      builder: (context, _) => m.SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          m.ButtonSegment(value: 'en', label: m.Text('English')),
          m.ButtonSegment(value: 'ta', label: m.Text('தமிழ்')),
        ],
        selected: {I18n.instance.code},
        onSelectionChanged: (s) => I18n.instance.setLanguage(s.first),
      ),
    );
  }
}

const Map<String, String> _ta = {
  "Name": "பெயர்",
  "Nickname": "செல்லப்பெயர்",
  "User ID": "பயனர் ஐடி",
  "Mobile": "கைபேசி",
  "Plan": "திட்டம்",
  "Plan type": "திட்ட வகை",
  "Email": "மின்னஞ்சல்",
  "Address": "முகவரி",
  "MAC address": "MAC முகவரி",
  "Modem owned by": "மோடம் உரிமையாளர்",
  "Status": "நிலை",
  "Installed on": "நிறுவிய தேதி",
  "Installation": "நிறுவல்",
  "Installed": "நிறுவப்பட்டது",
  "Pending": "நிலுவையில்",
  "Active": "செயலில்",
  "DeActive": "செயலற்றது",
  "Deactive": "செயலற்றது",
  "All": "அனைத்தும்",
  "Monthly": "மாதாந்திரம்",
  "Yearly": "ஆண்டுதோறும்",
  "Quarterly": "காலாண்டு",
  "Half-yearly": "அரையாண்டு",
  "Rent": "வாடகை",
  "Customer": "வாடிக்கையாளர்",
  "Not set": "அமைக்கப்படவில்லை",
  "Customers": "வாடிக்கையாளர்கள்",
  "Admin": "நிர்வாகி",
  "Manager": "மேலாளர்",
  "Staff": "ஊழியர்",
  "Viewer": "பார்வையாளர்",
  "Home": "முகப்பு",
  "Tasks": "பணிகள்",
  "Profile": "சுயவிவரம்",
  "Services": "சேவைகள்",
  "Service": "சேவை",
  "Cancel": "ரத்து செய்",
  "Delete": "நீக்கு",
  "Save": "சேமி",
  "Add": "சேர்",
  "Edit": "திருத்து",
  "Open": "திற",
  "OK": "சரி",
  "Call": "அழை",
  "Map": "வரைபடம்",
  "Show": "காட்டு",
  "Hide": "மறை",
  "Reset": "மீட்டமை",
  "Import": "இறக்குமதி",
  "Try again": "மீண்டும் முயற்சிக்கவும்",
  "Generate": "உருவாக்கு",
  "Copy and close": "நகலெடுத்து மூடு",
  "Save changes": "மாற்றங்களைச் சேமி",
  "Sign in": "உள்நுழை",
  "Sign out": "வெளியேறு",
  "Use the account your admin gave you.": "உங்கள் நிர்வாகி வழங்கிய கணக்கைப் பயன்படுத்தவும்.",
  "Username": "பயனர்பெயர்",
  "Password": "கடவுச்சொல்",
  "Server settings": "சேவையக அமைப்புகள்",
  "Server address": "சேவையக முகவரி",
  "Test connection": "இணைப்பைச் சோதி",
  "Customer Manager": "வாடிக்கையாளர் மேலாளர்",
  "PCS Customer Manager": "PCS வாடிக்கையாளர் மேலாளர்",
  "Forgot your password? Ask your admin to reset it.": "கடவுச்சொல்லை மறந்துவிட்டீர்களா? மீட்டமைக்க உங்கள் நிர்வாகியைக் கேளுங்கள்.",
  "Connected to the server.": "சேவையகத்துடன் இணைக்கப்பட்டது.",
  "Enter the server address first.": "முதலில் சேவையக முகவரியை உள்ளிடவும்.",
  "Enter your username and password.": "உங்கள் பயனர்பெயர் மற்றும் கடவுச்சொல்லை உள்ளிடவும்.",
  "Your session has ended. Please sign in again.": "உங்கள் அமர்வு முடிந்துவிட்டது. மீண்டும் உள்நுழையவும்.",
  "Cannot reach the server. Check the server address, and that the phone is on the same Wi-Fi.": "சேவையகத்தை அடைய முடியவில்லை. சேவையக முகவரியையும், தொலைபேசி அதே Wi-Fi-யில் உள்ளதா என்பதையும் சரிபார்க்கவும்.",
  "Wrong username or password": "பயனர்பெயர் அல்லது கடவுச்சொல் தவறானது",
  "This account is switched off. Ask your admin.": "இந்தக் கணக்கு நிறுத்தப்பட்டுள்ளது. நிர்வாகியைக் கேளுங்கள்.",
  "Session expired. Sign in again.": "அமர்வு முடிந்தது. மீண்டும் உள்நுழையவும்.",
  "Not signed in": "உள்நுழையவில்லை",
  "You do not have access to this action": "இந்தச் செயலுக்கு உங்களுக்கு அனுமதி இல்லை",
  "Change password": "கடவுச்சொல்லை மாற்று",
  "Set a new password": "புதிய கடவுச்சொல்லை அமைக்கவும்",
  "Save password": "கடவுச்சொல்லைச் சேமி",
  "Current password": "தற்போதைய கடவுச்சொல்",
  "New password (8+ characters)": "புதிய கடவுச்சொல் (8+ எழுத்துகள்)",
  "Type the new password again": "புதிய கடவுச்சொல்லை மீண்டும் உள்ளிடவும்",
  "For safety, choose your own password before you continue.": "பாதுகாப்புக்காக, தொடர்வதற்கு முன் உங்கள் சொந்த கடவுச்சொல்லைத் தேர்ந்தெடுக்கவும்.",
  "Enter your current password.": "உங்கள் தற்போதைய கடவுச்சொல்லை உள்ளிடவும்.",
  "The new password must be at least 8 characters.": "புதிய கடவுச்சொல் குறைந்தது 8 எழுத்துகள் இருக்க வேண்டும்.",
  "The two new passwords do not match.": "இரண்டு புதிய கடவுச்சொற்களும் பொருந்தவில்லை.",
  "Password changed.": "கடவுச்சொல் மாற்றப்பட்டது.",
  "Current password is wrong": "தற்போதைய கடவுச்சொல் தவறானது",
  "Edit my profile": "என் சுயவிவரத்தைத் திருத்து",
  "Full name": "முழுப் பெயர்",
  "Role": "பங்கு",
  "Please enter your name.": "உங்கள் பெயரை உள்ளிடவும்.",
  "Profile saved.": "சுயவிவரம் சேமிக்கப்பட்டது.",
  "Your role and the services you can see are set by the admin.": "உங்கள் பங்கும் நீங்கள் காணக்கூடிய சேவைகளும் நிர்வாகியால் அமைக்கப்படுகின்றன.",
  "Language": "மொழி",
  "English": "English",
  "Tamil": "தமிழ்",
  "Hello,": "வணக்கம்,",
  "Search": "தேடு",
  "Search name, phone or any detail": "பெயர், தொலைபேசி அல்லது எந்த விவரத்தையும் தேடுங்கள்",
  "Total": "மொத்தம்",
  "New installations": "புதிய நிறுவல்கள்",
  "This week": "இந்த வாரம்",
  "This month": "இந்த மாதம்",
  "Last month": "கடந்த மாதம்",
  "No services yet": "இன்னும் சேவைகள் இல்லை",
  "Ask the admin to give you access to a service.": "ஒரு சேவைக்கான அணுகலை வழங்க நிர்வாகியைக் கேளுங்கள்.",
  "Status missing": "நிலை இல்லை",
  "No status": "நிலை இல்லை",
  "Location needed": "இடம் தேவை",
  "Location not captured": "இடம் பதிவு செய்யப்படவில்லை",
  "Mobile number missing": "கைபேசி எண் இல்லை",
  "Duplicate mobile numbers": "மீண்டும் வரும் கைபேசி எண்கள்",
  "Needs attention": "கவனம் தேவை",
  "Everything looks good": "எல்லாம் சரியாக உள்ளது",
  "All installations done": "அனைத்து நிறுவல்களும் முடிந்தன",
  "Open your field tasks": "உங்கள் களப்பணிகளைத் திறக்கவும்",
  "Could not load the dashboard.": "டாஷ்போர்டை ஏற்ற முடியவில்லை.",
  "Search and filter": "தேடு மற்றும் வடிகட்டு",
  "No customers found.": "வாடிக்கையாளர்கள் இல்லை.",
  "Pending install": "நிறுவல் நிலுவை",
  "No location": "இடம் இல்லை",
  "Field tasks": "களப்பணிகள்",
  "Your to-do list": "உங்கள் செய்ய வேண்டியவை",
  "Installations": "நிறுவல்கள்",
  "No pending installations. Great work!": "நிலுவையில் நிறுவல்கள் இல்லை. சிறப்பான வேலை!",
  "Every installed customer has a location.": "நிறுவப்பட்ட ஒவ்வொரு வாடிக்கையாளருக்கும் இடம் பதிவாகியுள்ளது.",
  "Delete customer?": "வாடிக்கையாளரை நீக்கவா?",
  "Could not open the phone dialer.": "தொலைபேசி டயலரைத் திறக்க முடியவில்லை.",
  "Could not open Maps.": "வரைபடத்தைத் திறக்க முடியவில்லை.",
  "Could not load this customer.": "இந்த வாடிக்கையாளரை ஏற்ற முடியவில்லை.",
  "Installation pending": "நிறுவல் நிலுவையில்",
  "Mark it as installed when the device is set up at the customer's place.": "வாடிக்கையாளர் இடத்தில் சாதனம் அமைக்கப்பட்டதும் அதை நிறுவப்பட்டதாகக் குறிக்கவும்.",
  "Mark installed": "நிறுவப்பட்டதாகக் குறி",
  "Capture location": "இடத்தைப் பதிவு செய்",
  "Stand at the customer's place and capture the location with your phone's GPS.": "வாடிக்கையாளர் இடத்தில் நின்று உங்கள் தொலைபேசியின் GPS மூலம் இடத்தைப் பதிவு செய்யவும்.",
  "Connection": "இணைப்பு",
  "Contact": "தொடர்பு",
  "More details": "மேலும் விவரங்கள்",
  "Please check (found when the sheet was imported)": "சரிபார்க்கவும் (தாள் இறக்குமதி செய்தபோது கண்டறியப்பட்டது)",
  "Show password": "கடவுச்சொல்லைக் காட்டு",
  "Hide password": "கடவுச்சொல்லை மறை",
  "Location": "இடம்",
  "Not captured yet": "இன்னும் பதிவு செய்யப்படவில்லை",
  "Customer not found": "வாடிக்கையாளர் இல்லை",
  "You are not allowed to delete customers": "வாடிக்கையாளர்களை நீக்க உங்களுக்கு அனுமதி இல்லை",
  "You are not allowed to view customer passwords": "வாடிக்கையாளர் கடவுச்சொற்களைப் பார்க்க உங்களுக்கு அனுமதி இல்லை",
  "Edit customer": "வாடிக்கையாளரைத் திருத்து",
  "Add customer": "வாடிக்கையாளரைச் சேர்",
  "Service *": "சேவை *",
  "Choose the service": "சேவையைத் தேர்ந்தெடுக்கவும்",
  "Name *": "பெயர் *",
  "Enter the name": "பெயரை உள்ளிடவும்",
  "This email does not look right": "இந்த மின்னஞ்சல் சரியாகத் தெரியவில்லை",
  "User ID *": "பயனர் ஐடி *",
  "Enter the user ID": "பயனர் ஐடியை உள்ளிடவும்",
  "Password (leave empty to keep the old one)": "கடவுச்சொல் (பழையதையே வைத்திருக்க காலியாக விடவும்)",
  "Up to 6 digits": "அதிகபட்சம் 6 இலக்கங்கள்",
  "PON ID (like 2-10 or 2-10/3-15)": "PON ID (எ.கா. 2-10 அல்லது 2-10/3-15)",
  "Use the format 2-10 or 2-10/3-15": "2-10 அல்லது 2-10/3-15 வடிவத்தைப் பயன்படுத்தவும்",
  "Status *": "நிலை *",
  "Choose Active or DeActive": "செயலில் அல்லது செயலற்றது என்பதைத் தேர்ந்தெடுக்கவும்",
  "The location is not typed here. Staff capture it with the phone's GPS when they mark the installation.": "இடத்தை இங்கே தட்டச்சு செய்ய முடியாது. நிறுவலைக் குறிக்கும்போது ஊழியர்கள் தொலைபேசியின் GPS மூலம் பதிவு செய்வார்கள்.",
  "Complete installation": "நிறுவலை முடி",
  "Confirm installation": "நிறுவலை உறுதிசெய்",
  "Save location": "இடத்தைச் சேமி",
  "Get my location": "என் இடத்தைப் பெறு",
  "Read again": "மீண்டும் படி",
  "Reading GPS…": "GPS படிக்கிறது…",
  "Your reading": "உங்கள் பதிவு",
  "Latitude": "அட்சரேகை",
  "Longitude": "தீர்க்கரேகை",
  "Accuracy": "துல்லியம்",
  "PON ID (optional, like 2-10)": "PON ID (விருப்பம், எ.கா. 2-10)",
  "Installation saved.": "நிறுவல் சேமிக்கப்பட்டது.",
  "Location saved.": "இடம் சேமிக்கப்பட்டது.",
  "Location is switched off. Turn on Location (GPS) in the phone settings and try again.": "இடச்சேவை அணைக்கப்பட்டுள்ளது. தொலைபேசி அமைப்புகளில் Location (GPS) ஐ இயக்கி மீண்டும் முயற்சிக்கவும்.",
  "Location permission was not given. Allow it and try again.": "இட அனுமதி வழங்கப்படவில்லை. அனுமதித்து மீண்டும் முயற்சிக்கவும்.",
  "Location permission is blocked. Open the phone Settings > Apps > PCS > Permissions and allow Location.": "இட அனுமதி தடுக்கப்பட்டுள்ளது. தொலைபேசி Settings > Apps > PCS > Permissions சென்று Location ஐ அனுமதிக்கவும்.",
  "Could not get a GPS reading. Go outside or near a window, wait a few seconds and try again.": "GPS பதிவைப் பெற முடியவில்லை. வெளியே அல்லது ஜன்னல் அருகே சென்று சில விநாடிகள் காத்திருந்து மீண்டும் முயற்சிக்கவும்.",
  "Stand at the customer's place before you tap the button. The location is read from the phone's GPS and cannot be typed.": "பொத்தானை அழுத்தும் முன் வாடிக்கையாளர் இடத்தில் நிற்கவும். இடம் தொலைபேசியின் GPS-இலிருந்து படிக்கப்படுகிறது; தட்டச்சு செய்ய முடியாது.",
  "The location is read from the phone's GPS and cannot be typed.": "இடம் தொலைபேசியின் GPS-இலிருந்து படிக்கப்படுகிறது; தட்டச்சு செய்ய முடியாது.",
  "A fake location app seems to be on. Turn it off.": "போலி இட செயலி இயங்குவது போல் தெரிகிறது. அதை அணைக்கவும்.",
  "Excellent signal": "மிகச் சிறந்த சிக்னல்",
  "Good signal": "நல்ல சிக்னல்",
  "Weak signal. It may be refused, read again outside.": "பலவீனமான சிக்னல். நிராகரிக்கப்படலாம்; வெளியே சென்று மீண்டும் படிக்கவும்.",
  "A fake (mock) location was detected. Turn off any fake-location app and try again.": "போலி இடம் கண்டறியப்பட்டது. போலி இட செயலிகளை அணைத்து மீண்டும் முயற்சிக்கவும்.",
  "This installation is already marked as done": "இந்த நிறுவல் ஏற்கனவே முடிந்ததாகக் குறிக்கப்பட்டுள்ளது",
  "Complete the installation first": "முதலில் நிறுவலை முடிக்கவும்",
  "A location is already saved. Ask the admin to correct it.": "இடம் ஏற்கனவே சேமிக்கப்பட்டுள்ளது. திருத்த நிர்வாகியைக் கேளுங்கள்.",
  "Manage your team and services": "உங்கள் குழுவையும் சேவைகளையும் நிர்வகிக்கவும்",
  "Staff and access": "ஊழியர்கள் மற்றும் அணுகல்",
  "Add staff, choose their role and services, reset passwords": "ஊழியர்களைச் சேர்க்கவும், பங்கு மற்றும் சேவைகளைத் தேர்வு செய்யவும், கடவுச்சொற்களை மீட்டமைக்கவும்",
  "Add a new provider, change colours, choose what shows on cards": "புதிய வழங்குநரைச் சேர்க்கவும், நிறங்களை மாற்றவும், அட்டைகளில் காட்டுவதைத் தேர்வு செய்யவும்",
  "Import and export Excel": "Excel இறக்குமதி மற்றும் ஏற்றுமதி",
  "Load customers from an Excel sheet, or download them": "Excel தாளிலிருந்து வாடிக்கையாளர்களை ஏற்றவும் அல்லது பதிவிறக்கவும்",
  "Excel import and export": "Excel இறக்குமதி மற்றும் ஏற்றுமதி",
  "Import from Excel": "Excel-இலிருந்து இறக்குமதி",
  "Export to Excel": "Excel-க்கு ஏற்றுமதி",
  "Choose an .xlsx file. You will see a check first, and nothing is saved until you confirm.": ".xlsx கோப்பைத் தேர்ந்தெடுக்கவும். முதலில் சரிபார்ப்பு காட்டப்படும்; நீங்கள் உறுதிசெய்யும் வரை எதுவும் சேமிக்கப்படாது.",
  "Choose Excel file": "Excel கோப்பைத் தேர்ந்தெடு",
  "Dates are month first (MM/DD)": "தேதிகள் மாதம் முதலில் (MM/DD)",
  "Turn on only if dates like 03/04 show up wrong": "03/04 போன்ற தேதிகள் தவறாகத் தெரிந்தால் மட்டும் இயக்கவும்",
  "Download every customer of this service as an Excel file.": "இந்தச் சேவையின் அனைத்து வாடிக்கையாளர்களையும் Excel கோப்பாகப் பதிவிறக்கவும்.",
  "Include internet passwords": "இணைய கடவுச்சொற்களைச் சேர்",
  "Anyone who gets the file can read them. This is recorded in the audit log.": "கோப்பைப் பெறுபவர் அவற்றைப் படிக்க முடியும். இது தணிக்கைப் பதிவில் பதிவாகும்.",
  "Download Excel": "Excel பதிவிறக்கு",
  "Add a service first.": "முதலில் ஒரு சேவையைச் சேர்க்கவும்.",
  "Could not read that file. Try again.": "அந்தக் கோப்பைப் படிக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.",
  "Could not save or share the file.": "கோப்பைச் சேமிக்க அல்லது பகிர முடியவில்லை.",
  "Import customers?": "வாடிக்கையாளர்களை இறக்குமதி செய்யவா?",
  "Import finished": "இறக்குமதி முடிந்தது",
  "Rows to look at": "பார்க்க வேண்டிய வரிசைகள்",
  "File is too large (limit 10 MB)": "கோப்பு மிகப் பெரியது (வரம்பு 10 MB)",
  "The file could not be read. Upload a valid .xlsx file.": "கோப்பைப் படிக்க முடியவில்லை. சரியான .xlsx கோப்பைப் பதிவேற்றவும்.",
  "Edit service": "சேவையைத் திருத்து",
  "Add service": "சேவையைச் சேர்",
  "New service": "புதிய சேவை",
  "Enter the service name": "சேவையின் பெயரை உள்ளிடவும்",
  "Colour": "நிறம்",
  "Service is on": "சேவை இயக்கத்தில் உள்ளது",
  "Switch off to hide it from staff. Customers are kept.": "ஊழியர்களிடமிருந்து மறைக்க அணைக்கவும். வாடிக்கையாளர்கள் அப்படியே இருப்பர்.",
  "Extra fields": "கூடுதல் புலங்கள்",
  "Every customer has the standard fields. Add more here only if this provider needs extras, for example \"Router model\".": "ஒவ்வொரு வாடிக்கையாளருக்கும் நிலையான புலங்கள் உள்ளன. இந்த வழங்குநருக்கு கூடுதல் தேவைப்பட்டால் மட்டும் இங்கே சேர்க்கவும், எ.கா. \"Router model\".",
  "New field name": "புதிய புலத்தின் பெயர்",
  "Shown on customer cards": "வாடிக்கையாளர் அட்டைகளில் காட்டப்படுவன",
  "Name, nickname and status always show. Tick what else staff should see on each card.": "பெயர், செல்லப்பெயர் மற்றும் நிலை எப்போதும் காட்டப்படும். ஊழியர்கள் ஒவ்வொரு அட்டையிலும் காண வேண்டிய பிறவற்றைத் தேர்வு செய்யவும்.",
  "Tap Add service to create the first one.": "முதல் சேவையை உருவாக்க \"சேவையைச் சேர்\" என்பதை அழுத்தவும்.",
  "Standard fields": "நிலையான புலங்கள்",
  "Switched off": "நிறுத்தப்பட்டது",
  "A service with this name already exists": "இந்தப் பெயரில் ஒரு சேவை ஏற்கனவே உள்ளது",
  "Service not found": "சேவை இல்லை",
  "Add staff": "ஊழியரைச் சேர்",
  "Edit staff": "ஊழியரைத் திருத்து",
  "Account": "கணக்கு",
  "Sign-in": "உள்நுழைவு",
  "Username *": "பயனர்பெயர் *",
  "At least 3 characters": "குறைந்தது 3 எழுத்துகள்",
  "No spaces please": "இடைவெளி வேண்டாம்",
  "Temporary password *": "தற்காலிக கடவுச்சொல் *",
  "Temporary password": "தற்காலிக கடவுச்சொல்",
  "At least 8 characters": "குறைந்தது 8 எழுத்துகள்",
  "They will be asked to choose their own password when they first sign in.": "முதல் முறை உள்நுழையும்போது அவர்கள் தங்கள் சொந்த கடவுச்சொல்லைத் தேர்ந்தெடுக்க வேண்டும்.",
  "Details": "விவரங்கள்",
  "Full name *": "முழுப் பெயர் *",
  "Role and access": "பங்கு மற்றும் அணுகல்",
  "You cannot change your own role.": "உங்கள் சொந்த பங்கை மாற்ற முடியாது.",
  "Account is on": "கணக்கு இயக்கத்தில் உள்ளது",
  "You cannot switch yourself off.": "உங்களை நீங்களே நிறுத்த முடியாது.",
  "Switch off to stop them signing in.": "உள்நுழைவதை நிறுத்த அணைக்கவும்.",
  "Admins and managers see every service.": "நிர்வாகிகளும் மேலாளர்களும் அனைத்துச் சேவைகளையும் காண்பர்.",
  "Reset password": "கடவுச்சொல்லை மீட்டமை",
  "Reset password?": "கடவுச்சொல்லை மீட்டமைக்கவா?",
  "Passwords are stored scrambled, so nobody can read an old one. A reset gives a new temporary password.": "கடவுச்சொற்கள் மறைகுறியாக்கி சேமிக்கப்படுவதால் பழையதை யாரும் படிக்க முடியாது. மீட்டமைத்தால் புதிய தற்காலிக கடவுச்சொல் கிடைக்கும்.",
  "All services": "அனைத்துச் சேவைகள்",
  "Could not load the staff list.": "ஊழியர் பட்டியலை ஏற்ற முடியவில்லை.",
  "Full access, including staff, services and deleting.": "ஊழியர்கள், சேவைகள் மற்றும் நீக்குதல் உட்பட முழு அணுகல்.",
  "Sees every service and the full dashboard. Cannot manage staff.": "அனைத்துச் சேவைகளையும் முழு டாஷ்போர்டையும் காணலாம். ஊழியர்களை நிர்வகிக்க முடியாது.",
  "Works with the services given below. Can add and edit customers.": "கீழே உள்ள சேவைகளுடன் பணிபுரியலாம். வாடிக்கையாளர்களைச் சேர்க்கவும் திருத்தவும் முடியும்.",
  "Can only look at the services given below. Cannot change anything.": "கீழே உள்ள சேவைகளைப் பார்க்க மட்டுமே முடியும். எதையும் மாற்ற முடியாது.",
  "That username is already used": "அந்தப் பயனர்பெயர் ஏற்கனவே பயன்பாட்டில் உள்ளது",
  "User not found": "பயனர் இல்லை",
  "You cannot remove your own admin access": "உங்கள் சொந்த நிர்வாக அணுகலை நீக்க முடியாது",
  "Another customer already has this UserId": "மற்றொரு வாடிக்கையாளரிடம் இந்த UserId ஏற்கனவே உள்ளது",
  "A customer with this UserId already exists in this service": "இந்தச் சேவையில் இந்த UserId உடன் ஒரு வாடிக்கையாளர் ஏற்கனவே உள்ளார்",
  "This service is switched off": "இந்தச் சேவை நிறுத்தப்பட்டுள்ளது",
  "You do not have access to this service": "இந்தச் சேவைக்கு உங்களுக்கு அணுகல் இல்லை",
  "Only the admin can change the installation date": "நிறுவல் தேதியை நிர்வாகி மட்டுமே மாற்ற முடியும்",
};

final List<(RegExp, String)> _patterns = [
  (RegExp(r'^(\d+) installations? pending$', dotAll: true), "{1} நிறுவல்கள் நிலுவையில்"),
  (RegExp(r'^(\d+) customers?$', dotAll: true), "{1} வாடிக்கையாளர்கள்"),
  (RegExp(r'^No customers match "(.*)"\.$', dotAll: true), "\"{1}\" உடன் பொருந்தும் வாடிக்கையாளர்கள் இல்லை."),
  (RegExp(r'^(\d+) extra fields?$', dotAll: true), "{1} கூடுதல் புலங்கள்"),
  (RegExp(r'^(\d+) active {2}· {2}(\d+) deactive$', dotAll: true), "{1} செயலில்  ·  {2} செயலற்றது"),
  (RegExp(r'^(.*) will be removed permanently\. This cannot be undone\.$', dotAll: true), "{1} நிரந்தரமாக நீக்கப்படுவார். இதைத் திரும்பப் பெற முடியாது."),
  (RegExp(r'^Give this to (.*)\. It is shown only once\.$', dotAll: true), "இதை {1} இடம் கொடுக்கவும். இது ஒருமுறை மட்டுமே காட்டப்படும்."),
  (RegExp(r'^(.*) will get a temporary password and must choose a new one at the next sign in\.$', dotAll: true), "{1} க்கு தற்காலிக கடவுச்சொல் கிடைக்கும்; அடுத்த உள்நுழைவில் புதியதைத் தேர்ந்தெடுக்க வேண்டும்."),
  (RegExp(r'^(.*) \(switched off\)$', dotAll: true), "{1} (நிறுத்தப்பட்டது)"),
  (RegExp(r'^Server: (.*)$', dotAll: true), "சேவையகம்: {1}"),
  (RegExp(r'^Added: (.*)$', dotAll: true), "சேர்க்கப்பட்டது: {1}"),
  (RegExp(r'^Skipped \(already in the app\): (.*)$', dotAll: true), "தவிர்க்கப்பட்டது (ஏற்கனவே செயலியில் உள்ளது): {1}"),
  (RegExp(r'^Skipped \(problems in the sheet\): (.*)$', dotAll: true), "தவிர்க்கப்பட்டது (தாளில் சிக்கல்கள்): {1}"),
  (RegExp(r'^(\d+) customers will be added to (.*)\. (\d+) rows with problems and any customer that already exists will be skipped\.$', dotAll: true), "{2} இல் {1} வாடிக்கையாளர்கள் சேர்க்கப்படுவர். சிக்கல் உள்ள {3} வரிசைகளும் ஏற்கனவே உள்ள வாடிக்கையாளர்களும் தவிர்க்கப்படுவர்."),
  (RegExp(r'^(\d+) rows$', dotAll: true), "{1} வரிசைகள்"),
  (RegExp(r'^(\d+) ready to import$', dotAll: true), "{1} இறக்குமதிக்குத் தயார்"),
  (RegExp(r'^(\d+) with problems$', dotAll: true), "{1} சிக்கலுடன்"),
  (RegExp(r'^(\d+) already in app$', dotAll: true), "{1} ஏற்கனவே செயலியில்"),
  (RegExp(r'^Import (\d+) customers$', dotAll: true), "{1} வாடிக்கையாளர்களை இறக்குமதி செய்"),
  (RegExp(r'^…and (\d+) more$', dotAll: true), "…மேலும் {1}"),
  (RegExp(r'^about (\d+) m$', dotAll: true), "சுமார் {1} மீ"),
  (RegExp(r'^(.*) {2}\(tap to retry\)$', dotAll: true), "{1}  (மீண்டும் முயல தட்டவும்)"),
  (RegExp(r'^(.*) customers$', dotAll: true), "{1} வாடிக்கையாளர்கள்"),
  (RegExp(r'^Cannot show on cards: (.*)$', dotAll: true), "அட்டைகளில் காட்ட முடியாது: {1}"),
  (RegExp(r'^The server returned an error \((\d+)\)\.$', dotAll: true), "சேவையகம் பிழையைத் தந்தது ({1})."),
];
