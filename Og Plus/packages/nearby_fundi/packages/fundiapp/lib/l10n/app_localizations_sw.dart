// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swahili (`sw`).
class AppLocalizationsSw extends AppLocalizations {
  AppLocalizationsSw([String locale = 'sw']) : super(locale);

  @override
  String get appTitle => 'FUNDI APP';

  @override
  String get fundiAppTitle => 'FUNDI APP';

  @override
  String get hello => 'Habari';

  @override
  String get home => 'Nyumbani';

  @override
  String get settings => 'Mipangilio';

  @override
  String get language => 'Lugha';

  @override
  String get logout => 'Toka';

  @override
  String get deleteAccount => 'Futa Akaunti';

  @override
  String get profile => 'Wasifu';

  @override
  String get notifications => 'Arifa';

  @override
  String get aiAssistant => 'Msaidizi wa AI';

  @override
  String get chat => 'Gumzo';

  @override
  String get blog => 'Machapisho';

  @override
  String get more => 'Zaidi';

  @override
  String get comingSoon => 'Inakuja hivi karibuni!';

  @override
  String get quickActions => 'Vitendo vya Haraka';

  @override
  String get edit => 'Badilisha';

  @override
  String get faceCheckStop => 'Simamisha';

  @override
  String get faceCheckTips => 'Shika simu usawa wa macho penye mwanga. Vua kofia na miwani ya giza, kisha bonyeza Anza.';

  @override
  String faceCheckStepOf(int current, int total) {
    return 'Hatua $current kati ya $total';
  }

  @override
  String get journeyStartJourney => 'Nenda kwa mteja';

  @override
  String get journeyStartConfirmTitle => 'Nenda kwa mteja?';

  @override
  String get journeyWrongWay => 'Umekosea njia';

  @override
  String get journeyRerouting => 'Inatafuta njia mpya…';

  @override
  String get journeyWrongWaySpeak => 'Umekosea njia.';

  @override
  String get goodMorning => 'Habari za asubuhi';

  @override
  String get goodAfternoon => 'Habari za mchana';

  @override
  String get goodEvening => 'Habari za jioni';

  @override
  String get goodNight => 'Habari za usiku';

  @override
  String get newJobBadge => 'MPYA';

  @override
  String get viewTicket => 'Tazama tiketi';

  @override
  String get selectTicket => 'Chagua tiketi';

  @override
  String ticketPdfFailed(String error) {
    return 'Imeshindwa kutengeneza PDF: $error';
  }

  @override
  String get jobsSectionTitle => 'Kazi';

  @override
  String get oops => 'Lo!';

  @override
  String get cancel => 'Ghairi';

  @override
  String get confirm => 'Thibitisha';

  @override
  String get retry => 'Jaribu tena';

  @override
  String get password => 'Nenosiri';

  @override
  String get email => 'Barua pepe';

  @override
  String get emailInvalid => 'Weka barua pepe sahihi';

  @override
  String get phoneInvalid => 'Weka namba ya simu sahihi';

  @override
  String get experienceYears => 'Miaka ya uzoefu';

  @override
  String get experienceInvalid => 'Weka namba kati ya 0 na 80';

  @override
  String get accountInfo => 'Taarifa za akaunti';

  @override
  String get professionalInfo => 'Taarifa za kitaaluma';

  @override
  String get passwordRequiredForChange => 'Kubadilisha simu au barua pepe kunahitaji nenosiri lako';

  @override
  String get confirmPasswordTitle => 'Thibitisha nenosiri lako';

  @override
  String get couldNotLoadProfile => 'Imeshindwa kupakia wasifu wako';

  @override
  String get logoutTitle => 'Ondoka?';

  @override
  String get loggingOut => 'Inatoka…';

  @override
  String logoutFailed(Object error) {
    return 'Imeshindwa kutoka: $error';
  }

  @override
  String get regFaceAuto => 'OTOMATIKI';

  @override
  String get regFaceManual => 'MWENYEWE';

  @override
  String get notifBlockedByOs => 'Arifa zimezuiwa kwenye mipangilio ya simu yako. Ziruhusu kwa programu hii kisha jaribu tena.';

  @override
  String get regFingerprintReason => 'Gusa kitambuzi cha alama za vidole kuthibitisha ni wewe';

  @override
  String get regFingerprintUnavailable => 'Hakuna alama ya kidole iliyosajiliwa kwenye simu hii. Iongeze kwenye Mipangilio kisha ujaribu tena.';

  @override
  String get regFingerprintLocked => 'Majaribio mengi mno. Subiri kidogo kisha ujaribu tena.';

  @override
  String get regFingerprintDuplicateTitle => 'Tayari umesajiliwa';

  @override
  String get regFingerprintDuplicateBody => 'Akaunti ya fundi tayari imesajiliwa kwenye simu hii. Tafadhali ingia badala yake.';

  @override
  String get regFingerprintGoLogin => 'Nenda kuingia';

  @override
  String get loginFingerprintBtn => 'Ingia kwa alama ya kidole';

  @override
  String get loginFingerprintReason => 'Thibitisha ni wewe ili uingie';

  @override
  String get loginFingerprintFailed => 'Alama ya kidole haijatambuliwa. Jaribu tena au tumia nenosiri.';

  @override
  String get payTypeLabel => 'Aina ya malipo';

  @override
  String get payLipaNumberHint => 'Tarakimu 4 hadi 12';

  @override
  String get payBankNumberHint => 'Tarakimu 6 hadi 20';

  @override
  String get payNumberRequired => 'Namba ya akaunti inahitajika';

  @override
  String get payNumberInvalid => 'Tafadhali angalia namba ya akaunti';

  @override
  String get payAccountNameRequired => 'Weka jina lililo kwenye akaunti';

  @override
  String get paySecurityNote => 'Akaunti yako ya malipo imesimbwa kwa usalama na inaonyeshwa kwa kufichwa baada ya kuhifadhiwa.';

  @override
  String get payTitle => 'Taarifa za akaunti yako';

  @override
  String get paySubtitle => 'Unakolipwa wapi';

  @override
  String get paySaved => 'Taarifa za akaunti zimehifadhiwa.';

  @override
  String get payRemoved => 'Taarifa za akaunti zimeondolewa.';

  @override
  String get payGenericError => 'Hitilafu imetokea. Jaribu tena.';

  @override
  String get paySave => 'Hifadhi';

  @override
  String get payRemove => 'Ondoa akaunti';

  @override
  String get payOptionalTitle => 'Taarifa za akaunti (si lazima)';

  @override
  String get payOptionalSubtitle => 'Ulipwe wapi? Ongeza moja, au ruka na uongeze baadaye.';

  @override
  String get payLoadFailedOptional => 'Imeshindwa kupakia akaunti. Bado unaweza kuongeza au kuruka.';

  @override
  String get payRemoveAndSkip => 'Ondoa akaunti na uruke';

  @override
  String get paySkip => 'Ruka kwa sasa';

  @override
  String get payNotAdded => 'Haijaongezwa (si lazima).';

  @override
  String get payAdd => 'Ongeza taarifa za akaunti';

  @override
  String get payChange => 'Badilisha taarifa za akaunti';

  @override
  String get payTypeMobile => 'Pesa ya simu';

  @override
  String get payTypeLipa => 'Namba ya Lipa';

  @override
  String get payTypeBank => 'Akaunti ya benki';

  @override
  String get payMobileNumber => 'Namba ya simu';

  @override
  String get payLipaNumber => 'Namba ya Lipa';

  @override
  String get payBankNumber => 'Namba ya akaunti ya benki';

  @override
  String get payMobileHint => '682131140';

  @override
  String get payMobileHelper => 'Weka tarakimu 9 zinazoanza na 6 au 7';

  @override
  String get payAccountName => 'Jina la akaunti';

  @override
  String get payAccountNameHint => 'Jina kama lilivyosajiliwa kwa mtoa huduma';

  @override
  String get payBankName => 'Jina la benki';

  @override
  String get payProviderOptional => 'Mtoa huduma (si lazima)';

  @override
  String get payMobileProviderHint => 'mf. M-Pesa, Tigo Pesa, Airtel Money';

  @override
  String get payLipaProviderHint => 'mf. Mtoa huduma wa Lipa Namba';

  @override
  String get payBankProviderHint => 'mf. CRDB, NMB, Equity…';

  @override
  String get payConfirmPassword => 'Thibitisha nenosiri lako';

  @override
  String get payPasswordHint => 'Nenosiri';

  @override
  String get locTitle => 'Badili eneo';

  @override
  String get locCurrent => 'Eneo la sasa';

  @override
  String get locNew => 'Eneo jipya';

  @override
  String get locReview => 'Kagua na utume';

  @override
  String get locConfirmTitle => 'Thibitisha mabadiliko ya eneo';

  @override
  String get locConfirmBody => 'Eneo lako litabadilika baada tu ya msimamizi kuidhinisha.';

  @override
  String get locReasonLabel => 'Sababu ya mabadiliko';

  @override
  String get locReasonHint => 'Kwa nini unabadili eneo?';

  @override
  String get locReasonMin => 'Angalau herufi 10';

  @override
  String get locSubmit => 'Tuma';

  @override
  String get locSubmitted => 'Imetumwa. Inasubiri idhini ya msimamizi.';

  @override
  String get locSubmitFailed => 'Ombi halikutumwa. Tafadhali jaribu tena.';

  @override
  String get locLoadFailed => 'Imeshindikana kupakia eneo lako.';

  @override
  String get locPendingTitle => 'Inasubiri idhini';

  @override
  String get locPendingBody => 'Unaweza kutuma ombi lingine baada ya hili kupitiwa.';

  @override
  String get locYourReason => 'Sababu yako';

  @override
  String get locRejectedTitle => 'Ombi lako la mwisho lilikataliwa';

  @override
  String get locRejectionReason => 'Sababu ya kukataliwa';

  @override
  String get locBlockedNote => 'Eneo lililokataliwa hubaki limezuiwa hadi msimamizi alifungulie.';

  @override
  String get locNeedsApproval => 'Gusa kubadili. Inahitaji idhini ya msimamizi.';

  @override
  String get locNoPlaceName => 'Jina la eneo halikupatikana. Chagua tena, au andika jina la eneo.';

  @override
  String get mapSearchFailed => 'Utafutaji umeshindikana. Jaribu tena.';

  @override
  String get mapNoResults => 'Hakuna eneo lililopatikana.';

  @override
  String get registrationSessionLost => 'Kikao cha usajili kimepotea. Tafadhali anza upya.';

  @override
  String otpResentTo(Object identifier) {
    return 'OTP imetumwa tena kwa $identifier';
  }

  @override
  String get failedToResendOtp => 'Imeshindwa kutuma tena OTP';

  @override
  String resendAvailableIn(Object seconds) {
    return 'Inapatikana tena baada ya sekunde $seconds';
  }

  @override
  String get didntReceiveCode => 'Hukupokea msimbo?';

  @override
  String get sending => 'Inatuma...';

  @override
  String get wait => 'Subiri...';

  @override
  String get resend => 'Tuma tena';

  @override
  String get enter6DigitOtp => 'Weka OTP ya tarakimu 6';

  @override
  String get passwordMinLength => 'Nenosiri lazima liwe na herufi 8 au zaidi';

  @override
  String get passwordsDoNotMatch => 'Manenosiri hayafanani';

  @override
  String get enterValidEmail => 'Weka barua pepe sahihi';

  @override
  String get faceCheckTitle => 'Uhakiki wa uso';

  @override
  String get faceCheckSubtitle => 'Tumia mwanga mzuri, vua kofia au miwani ya giza.';

  @override
  String get faceCheckStart => 'Anza uhakiki';

  @override
  String get faceCheckTryAgain => 'Jaribu tena';

  @override
  String get faceCheckReady => 'Anza ukiwa tayari';

  @override
  String get faceCheckRetryPrompt => 'Jaribu tena';

  @override
  String get faceCheckOpeningCamera => 'Inafungua kamera…';

  @override
  String get faceCheckSaving => 'Inahifadhi…';

  @override
  String get faceCheckInterrupted => 'Zoezi limekatizwa. Jaribu tena.';

  @override
  String get faceCheckPermissionDenied => 'Ruhusu kamera kwenye mipangilio ya simu, kisha jaribu tena.';

  @override
  String get faceCheckCameraOpenFailed => 'Imeshindwa kufungua kamera ya mbele.';

  @override
  String get faceCheckNoFaceTimeout => 'Hatukuona uso wako. Jaribu tena penye mwanga zaidi.';

  @override
  String get faceCheckTimeout => 'Muda umeisha. Jaribu tena.';

  @override
  String get faceCheckCameraUnreadable => 'Kamera ya simu hii haikusomeka. Sasisha programu kisha jaribu tena.';

  @override
  String get faceCheckStartFailed => 'Imeshindwa kuanza. Jaribu tena.';

  @override
  String get faceCheckUpdateApp => 'Tafadhali sasisha programu kisha jaribu tena.';

  @override
  String get faceCheckCaptureFailed => 'Imeshindikana. Jaribu tena.';

  @override
  String get faceCheckSaveFailed => 'Imeshindwa kuhifadhi. Jaribu tena.';

  @override
  String get faceHintNoFace => 'Weka uso wako ndani ya duara';

  @override
  String get faceHintMoveCloser => 'Sogea karibu kidogo';

  @override
  String get faceHintMoveBack => 'Rudi nyuma kidogo';

  @override
  String get faceHintCentreFace => 'Weka uso katikati';

  @override
  String get faceHintMoreLight => 'Giza sana. Elekea kwenye mwanga.';

  @override
  String get faceHintLookStraight => 'Tazama moja kwa moja kwenye kamera';

  @override
  String get faceHintHoldStill => 'Tulia';

  @override
  String get faceHintTurnLeft => 'Geuza kichwa polepole KUSHOTO kwako';

  @override
  String get faceHintTurnRight => 'Geuza kichwa polepole KULIA kwako';

  @override
  String get faceHintBlink => 'Pepesa macho';

  @override
  String journeyEtaMin(int min) {
    return 'Dakika $min';
  }

  @override
  String get journeyTitle => 'Safari';

  @override
  String get journeyVoice => 'Sauti';

  @override
  String get journeyRefresh => 'Onyesha upya';

  @override
  String get journeyRetry => 'Jaribu tena';

  @override
  String get journeyBack => 'Rudi';

  @override
  String get journeyOk => 'Sawa';

  @override
  String get journeyCustomer => 'Mteja';

  @override
  String get journeyFindingRoute => 'Inatafuta njia ya barabara…';

  @override
  String get journeyZoomIn => 'Kuza';

  @override
  String get journeyZoomOut => 'Punguza';

  @override
  String get journeyWholeRoute => 'Njia nzima';

  @override
  String get journeyTurnMapWithMe => 'Zungusha ramani';

  @override
  String get journeyFollow => 'Fuata';

  @override
  String get journeyRoadsYouWillPass => 'Sehemu utakazopita';

  @override
  String get journeyNotStarted => 'Haijaanza';

  @override
  String get journeyFundiOnTheWay => 'Fundi yuko njiani';

  @override
  String get journeyOnTheWay => 'Uko njiani';

  @override
  String get journeyFundiArrived => 'Fundi amefika';

  @override
  String get journeyYouArrived => 'Nimefika';

  @override
  String get journeyCancelled => 'Safari imesitishwa';

  @override
  String get journeyNowOn => 'Sasa uko';

  @override
  String get journeyDistanceLeft => 'Umbali';

  @override
  String get journeyTimeLeft => 'Muda';

  @override
  String get journeyArrival => 'Utafika';

  @override
  String get journeyCancelJourney => 'Sitisha safari';

  @override
  String get journeyStartConfirmBody => 'Mteja atapata arifa na barua pepe kuwa uko njiani, na tena utakapofika.';

  @override
  String get journeyStart => 'Anza';

  @override
  String get journeyCancelConfirmTitle => 'Sitisha safari?';

  @override
  String get journeyCancelConfirmBody => 'Mteja ataarifiwa umesitisha safari.';

  @override
  String get journeyCancelledSnack => 'Safari imesitishwa.';

  @override
  String get journeyStartedSpeak => 'Safari imeanza.';

  @override
  String get journeyYouArrivedSpeak => 'Umefika.';

  @override
  String get journeyFundiArrivedSpeak => 'Fundi wako amefika.';

  @override
  String get journeyYouArrivedTitle => 'Nimefika';

  @override
  String get journeyFundiArrivedTitle => 'Fundi wako amefika';

  @override
  String get journeyYouArrivedBody => 'Umefika kwa mteja. Mteja anaarifiwa kwa arifa na barua pepe.';

  @override
  String get journeyFundiArrivedBody => 'Fundi yuko ulipo.';

  @override
  String get journeyNoLocation => 'Mteja hakushiriki eneo lake kwa kazi hii.';

  @override
  String get journeyEnableGps => 'Tafadhali washa eneo (GPS) la simu yako.';

  @override
  String get journeyLocationPermission => 'Ruhusa ya eneo inahitajika ili kuanza safari.';

  @override
  String get journeyOutsideTanzania => 'Eneo lako liko nje ya Tanzania.';

  @override
  String get journeyLocationFailed => 'Imeshindwa kupata eneo lako. Jaribu tena.';

  @override
  String get journeyInProgressNotifTitle => 'Safari inaendelea';

  @override
  String get journeyInProgressNotifText => 'Unashiriki eneo lako na mteja';

  @override
  String get journeyPlaceLabel => 'Mahali: ';

  @override
  String get journeyPlaceFinding => 'Inatafuta…';

  @override
  String get journeyPlaceNotShared => 'Mteja hakushiriki eneo';

  @override
  String get journeyArriveAtCustomer => 'Utafika kwa mteja';

  @override
  String get journeyHeadOut => 'Anza safari';

  @override
  String journeyHeadOutOn(String road) {
    return 'Anza safari kwenye $road';
  }

  @override
  String get journeyEnterRoundabout => 'Ingia mzunguko';

  @override
  String journeyEnterRoundaboutOnto(String road) {
    return 'Ingia mzunguko kuingia $road';
  }

  @override
  String journeyRoundaboutExit(int exit) {
    return 'Mzungukoni, toka njia ya $exit';
  }

  @override
  String journeyRoundaboutExitOnto(int exit, String road) {
    return 'Mzungukoni, toka njia ya $exit kuingia $road';
  }

  @override
  String get journeyTurnLeft => 'Pinda kushoto';

  @override
  String journeyTurnLeftOnto(String road) {
    return 'Pinda kushoto kuingia $road';
  }

  @override
  String get journeyTurnRight => 'Pinda kulia';

  @override
  String journeyTurnRightOnto(String road) {
    return 'Pinda kulia kuingia $road';
  }

  @override
  String get journeySlightLeft => 'Elekea kushoto kidogo';

  @override
  String journeySlightLeftOnto(String road) {
    return 'Elekea kushoto kidogo kuingia $road';
  }

  @override
  String get journeySlightRight => 'Elekea kulia kidogo';

  @override
  String journeySlightRightOnto(String road) {
    return 'Elekea kulia kidogo kuingia $road';
  }

  @override
  String get journeySharpLeft => 'Kata kushoto kabisa';

  @override
  String journeySharpLeftOnto(String road) {
    return 'Kata kushoto kabisa kuingia $road';
  }

  @override
  String get journeySharpRight => 'Kata kulia kabisa';

  @override
  String journeySharpRightOnto(String road) {
    return 'Kata kulia kabisa kuingia $road';
  }

  @override
  String get journeyUturn => 'Geuza urudi';

  @override
  String journeyUturnOnto(String road) {
    return 'Geuza urudi kuingia $road';
  }

  @override
  String get journeyContinueStraight => 'Endelea moja kwa moja';

  @override
  String journeyContinueStraightOn(String road) {
    return 'Endelea moja kwa moja kwenye $road';
  }

  @override
  String journeyInMetres(int metres, String instruction) {
    return 'Baada ya mita $metres, $instruction';
  }

  @override
  String get regStep1Failed => 'Imeshindwa kufungua akaunti yako. Tafadhali angalia taarifa zako na ujaribu tena.';

  @override
  String get regOtpDeliveryFailed => 'Akaunti imefunguliwa, lakini hatukuweza kutuma msimbo sasa. Bonyeza Tuma Tena kwenye skrini inayofuata.';

  @override
  String regOtpSentSms(Object recipient) {
    return 'Tumetuma msimbo wa tarakimu 6 kwa SMS kwenda $recipient';
  }

  @override
  String regOtpSentEmail(Object recipient) {
    return 'Tumetuma msimbo wa tarakimu 6 kwenye barua pepe yako $recipient';
  }

  @override
  String get stepperAccount => 'Akaunti';

  @override
  String get stepperId => 'ID';

  @override
  String get stepperThumb => 'Gumba';

  @override
  String get stepperFace => 'Uso';

  @override
  String get stepperKin => 'Ndugu';

  @override
  String get stepperPayout => 'Malipo';

  @override
  String get stepperReview => 'Kagua';

  @override
  String stepperDone(int n) {
    return 'Hatua $n imekamilika';
  }

  @override
  String stepperCurrent(int n) {
    return 'Hatua $n ya sasa';
  }

  @override
  String stepperUpcoming(int n) {
    return 'Hatua $n';
  }

  @override
  String get svcTitle => 'Chagua huduma zako';

  @override
  String get svcSubtitle => 'Utatoa huduma gani kama fundi?';

  @override
  String get svcYourAccount => 'Akaunti yako';

  @override
  String svcContinueCount(int count) {
    return 'Endelea · $count';
  }

  @override
  String get svcSearchHint => 'Tafuta huduma au aina';

  @override
  String get svcOtherCategory => 'Huduma nyingine';

  @override
  String get svcNoResults => 'Hakuna huduma iliyopatikana';

  @override
  String get svcCurrent => 'Ipo kwenye wasifu wako';

  @override
  String get svcToAdd => 'Za kuongeza';

  @override
  String get svcToRemove => 'Za kuondoa';

  @override
  String get svcBlocked => 'Ilikataliwa: huwezi kuongeza huduma hii';

  @override
  String get svcSelectOne => 'Chagua angalau huduma moja';

  @override
  String svcSelectedCount(Object count) {
    return 'Huduma zilizochaguliwa: $count';
  }

  @override
  String get svcReviewChanges => 'Kagua mabadiliko';

  @override
  String get svcConfirmTitle => 'Thibitisha mabadiliko ya huduma';

  @override
  String get svcConfirmBody => 'Msimamizi lazima aidhinishe mabadiliko haya kabla wasifu wako kubadilika.';

  @override
  String get svcReasonLabel => 'Sababu ya mabadiliko';

  @override
  String get svcReasonHint => 'Eleza kwa nini unabadilisha huduma zako';

  @override
  String get svcReasonMin => 'Andika angalau herufi 10';

  @override
  String get svcCancel => 'Ghairi';

  @override
  String get svcSubmit => 'Tuma kwa idhini';

  @override
  String get svcSubmitted => 'Ombi lako limetumwa kwa idhini';

  @override
  String get svcSubmitFailed => 'Imeshindikana kutuma ombi lako. Tafadhali jaribu tena.';

  @override
  String get svcLoadFailed => 'Imeshindikana kupakia huduma. Tafadhali jaribu tena.';

  @override
  String get svcRetry => 'Jaribu tena';

  @override
  String get svcPendingTitle => 'Inasubiri idhini';

  @override
  String get svcPendingBody => 'Huduma zako za sasa hazijabadilika. Unaweza kutuma ombi jingine baada ya hili kupitiwa.';

  @override
  String get svcYourReason => 'Sababu yako';

  @override
  String get svcRejectedTitle => 'Ombi lako la mwisho lilikataliwa';

  @override
  String get svcRejectionReason => 'Sababu';

  @override
  String get svcSubmitting => 'Inawasilisha mabadiliko...';

  @override
  String get svcBack => 'Rudi';

  @override
  String get svcClearSearch => 'Futa utafutaji';

  @override
  String get svcDiscardTitle => 'Ghairi mabadiliko?';

  @override
  String get svcDiscardBody => 'Uchaguzi wako haujatumwa na utapotea.';

  @override
  String get svcDiscard => 'Ghairi';

  @override
  String get svcKeepEditing => 'Endelea kuhariri';

  @override
  String get locTitleStep => 'Weka eneo lako';

  @override
  String get locSubtitle => 'Tunatumia hili kukuunganisha na wateja walio karibu. Chaguo-msingi ni ulipo sasa.';

  @override
  String get locRequired => 'Tafadhali weka eneo lako kwanza.';

  @override
  String get locPhoneMissing => 'Namba ya simu haipo. Tafadhali rudi hatua ya 1.';

  @override
  String get locSelectService => 'Chagua angalau huduma moja.';

  @override
  String locServicesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Huduma $count zimechaguliwa',
      one: 'Huduma 1 imechaguliwa',
    );
    return '$_temp0';
  }

  @override
  String get thumbTitle => 'Picha ya dole gumba';

  @override
  String thumbSubtitle(String side) {
    return 'Weka dole gumba la $side ndani ya duara, takribani sm 10 kutoka kwenye kamera.';
  }

  @override
  String get thumbSideLeft => 'KUSHOTO';

  @override
  String get thumbSideRight => 'KULIA';

  @override
  String get thumbLeft => 'Gumba la kushoto';

  @override
  String get thumbRight => 'Gumba la kulia';

  @override
  String get thumbCapture => 'Piga picha';

  @override
  String get thumbRetake => 'Rudia';

  @override
  String get thumbConfirm => 'Thibitisha';

  @override
  String get thumbTooDark => 'Giza sana. Ongeza mwanga.';

  @override
  String get thumbTooBright => 'Mwanga mkali sana. Zima taa.';

  @override
  String get thumbBlurry => 'Picha haiko wazi. Tulia kisha jaribu tena.';

  @override
  String get thumbUnreadable => 'Imeshindwa kusoma picha.';

  @override
  String get thumbCameraFailed => 'Imeshindwa kufungua kamera. Ruhusu kamera kisha jaribu tena.';

  @override
  String get thumbCaptureFailed => 'Imeshindikana. Jaribu tena.';

  @override
  String get thumbSaveFailed => 'Imeshindwa kuhifadhi. Jaribu tena.';

  @override
  String get welcomeBack => 'Karibu Tena';

  @override
  String get signInManage => 'Ingia ili kusimamia huduma zako';

  @override
  String get emailAddress => 'Barua Pepe';

  @override
  String get forgotPassword => 'Umesahau Nenosiri?';

  @override
  String get signIn => 'Ingia';

  @override
  String get dontHaveAccount => 'Huna akaunti?';

  @override
  String get signUp => 'Jisajili';

  @override
  String get becomeFundi => 'Kuwa Fundi';

  @override
  String get joinProvider => 'Jiunge kama mtoa huduma';

  @override
  String get fundiRegistration => 'Usajili wa Fundi';

  @override
  String get fillDetails => 'Jaza taarifa zako ili uanze kuhudumia wateja';

  @override
  String get phoneNumber => 'Namba ya Simu';

  @override
  String get serviceArea => 'Eneo la Huduma';

  @override
  String get selectServices => 'Chagua Huduma';

  @override
  String get confirmPassword => 'Thibitisha Nenosiri';

  @override
  String get registerAsFundi => 'Jisajili kama Fundi';

  @override
  String get alreadyHaveAccount => 'Tayari una akaunti?';

  @override
  String get verificationCode => 'Msimbo wa Uthibitisho';

  @override
  String get enterCodeSent => 'Weka msimbo uliotumwa kwa';

  @override
  String get enterOtp => 'Weka OTP';

  @override
  String get otpSent => 'Msimbo wa tarakimu 6 umetumwa kwenye barua pepe yako';

  @override
  String get verifyOtp => 'Thibitisha OTP';

  @override
  String get backToSignIn => 'Rudi Kuingia';

  @override
  String get noWorries => 'Usijali — tutakutumia msimbo wa kubadilisha';

  @override
  String get resetPassword => 'Weka Upya Nenosiri';

  @override
  String get enterEmailReset => 'Weka barua pepe yako ili upokee msimbo wa uthibitisho';

  @override
  String get sendResetCode => 'Tuma Msimbo wa Kubadilisha';

  @override
  String get setNewPassword => 'Weka Nenosiri Jipya';

  @override
  String get otpSentTo => 'OTP imetumwa kwa';

  @override
  String get otpCode => 'Msimbo wa OTP';

  @override
  String get newPassword => 'Nenosiri Jipya';

  @override
  String get resetPasswordButton => 'Weka Upya Nenosiri';

  @override
  String get loginBack => 'Rudi';

  @override
  String get loginTheme => 'Mandhari';

  @override
  String get loginThemeLight => 'Nyepesi';

  @override
  String get loginThemeDark => 'Nyeusi';

  @override
  String get loginEmail => 'Barua pepe';

  @override
  String get loginPhone => 'Simu';

  @override
  String get loginEmailHint => 'you@example.com';

  @override
  String get loginPhoneHint => '712345678';

  @override
  String get loginEnterValidEmail => 'Weka barua pepe sahihi';

  @override
  String get loginEnterPhone => 'Weka namba ya simu';

  @override
  String get loginPhoneDigits => 'Inahitaji tarakimu 7–15';

  @override
  String get loginPasswordMin => 'Angalau herufi 6';

  @override
  String get loginSearchCountry => 'Tafuta nchi...';

  @override
  String get loginNoCountry => 'Hakuna nchi iliyopatikana';

  @override
  String get loginIAgree => 'Nakubali';

  @override
  String get loginTerms => 'Vigezo na Masharti';

  @override
  String get loginAnd => 'na';

  @override
  String get loginPrivacy => 'Sera ya Faragha';

  @override
  String get loginAcceptTerms => 'Tafadhali kubali Vigezo na Masharti ili kuendelea';

  @override
  String get loginBrandTagline => 'Ajiri. Simamia. Maliza kazi.';

  @override
  String get loginHome => 'Nyumbani';

  @override
  String get loginRememberMe => 'Nikumbuke';

  @override
  String loginContinueAs(Object name) {
    return 'Endelea kama $name';
  }

  @override
  String get loginUseAnother => 'Tumia akaunti nyingine';

  @override
  String get loginFailed => 'Imeshindikana kuingia. Tafadhali jaribu tena.';

  @override
  String get loginNetworkError => 'Hitilafu ya mtandao. Angalia muunganisho wako kisha ujaribu tena.';

  @override
  String get loginNotFundiAccount => 'Akaunti hii si ya Fundi. Tafadhali tumia programu ya wateja ya NearbyFundi.';

  @override
  String get loginSavedLoginInvalid => 'Taarifa za kuingia zilizohifadhiwa hazifai tena. Tafadhali ingia tena.';

  @override
  String get loginSessionExpired => 'Muda wa kikao umeisha. Tafadhali ingia tena.';

  @override
  String get loginRegistrationExpired => 'Kikao cha usajili kimeisha. Tafadhali anza upya.';

  @override
  String get loginPhoneTaken => 'Namba hii ya simu tayari imesajiliwa. Tafadhali ingia au tumia namba nyingine.';

  @override
  String get loginPhoneDeleted => 'Namba hii ya simu ilikuwa ya akaunti iliyofutwa. Wasiliana na msaada ili kuirejesha, au tumia namba nyingine.';

  @override
  String get loginEmailTaken => 'Barua pepe hii tayari imesajiliwa. Tafadhali ingia au tumia barua pepe nyingine.';

  @override
  String get loginIdTaken => 'Namba hii ya kitambulisho tayari imesajiliwa. Wasiliana na msaada ikiwa unaamini ni kosa.';

  @override
  String get loginStepsIncomplete => 'Baadhi ya hatua za usajili hazijakamilika. Rudi nyuma uzikamilishe kabla ya kuwasilisha.';

  @override
  String get loginSubmitFailed => 'Imeshindikana kuwasilisha usajili. Tafadhali jaribu tena.';

  @override
  String get myProfile => 'Profaili';

  @override
  String get editProfile => 'Hariri Wasifu';

  @override
  String get profileDetails => 'Maelezo ya Wasifu';

  @override
  String get updateInfo => 'Sasisha Taarifa Zako';

  @override
  String get name => 'Jina Kamili';

  @override
  String get phone => 'Simu';

  @override
  String get bio => 'Maelezo Mafupi';

  @override
  String get hourlyRate => 'Gharama kwa Saa (TZS)';

  @override
  String get area => 'Eneo la Huduma';

  @override
  String get experience => 'Uzoefu';

  @override
  String get years => 'miaka';

  @override
  String get tzs => 'TZS';

  @override
  String get accountStatus => 'Hali ya Akaunti';

  @override
  String get active => 'Hai';

  @override
  String get onlineStatus => 'Hali ya Mtandaoni';

  @override
  String get servicesIOffer => 'Huduma Ninazotoa';

  @override
  String get noServicesSelected => 'Hakuna huduma zilizochaguliwa';

  @override
  String get saveChanges => 'Hifadhi Mabadiliko';

  @override
  String get updateFailed => 'Imeshindwa kusasisha';

  @override
  String get back => 'Rudi';

  @override
  String get refresh => 'Onyesha Upya';

  @override
  String get newPost => 'Chapisho Jipya';

  @override
  String get photos => 'Picha';

  @override
  String get addAtLeastOnePhoto => 'Ongeza angalau picha moja.';

  @override
  String get failedToSavePost => 'Imeshindwa kuhifadhi chapisho';

  @override
  String get deleteFailed => 'Imeshindwa kufuta';

  @override
  String get imageNotAvailable => 'Picha haipatikani';

  @override
  String get portfolioEmptySubtitle => 'Shiriki kazi yako na picha ili kujenga kwingineko yako.';

  @override
  String get justNow => 'Sasa hivi';

  @override
  String minutesAgo(Object minutes) {
    return 'Dakika $minutes zilizopita';
  }

  @override
  String hoursAgo(Object hours) {
    return 'Saa $hours zilizopita';
  }

  @override
  String daysAgo(Object days) {
    return 'Siku $days zilizopita';
  }

  @override
  String get editPost => 'Hariri Chapisho';

  @override
  String get deletePostAction => 'Futa Chapisho';

  @override
  String get addPost => 'Ongeza Chapisho';

  @override
  String get portfolioFailedToLoad => 'Imeshindwa kupakia kwingineko';

  @override
  String get portfolioUpdateFailed => 'Imeshindwa kusasisha kwingineko';

  @override
  String get portfolioDeleteFailed => 'Imeshindwa kufuta chapisho';

  @override
  String get serviceLabel => 'Huduma';

  @override
  String get customerLabel => 'Mteja';

  @override
  String get descriptionLabel => 'Maelezo';

  @override
  String get jobNumberLabel => 'Namba ya Kazi';

  @override
  String get categoryLabel => 'Kategoria';

  @override
  String get ticketLabel => 'Tiketi';

  @override
  String get createdOn => 'Iliundwa';

  @override
  String get startedOn => 'Ilianza';

  @override
  String get completedOnLabel => 'Ilikamilika';

  @override
  String get requests => 'Maombi';

  @override
  String get filterByCustomerService => 'Chuja kwa mteja, huduma…';

  @override
  String get noRequests => 'Hakuna maombi bado';

  @override
  String get noMatchingRequests => 'Hakuna maombi yanayolingana';

  @override
  String get accept => 'Kubali';

  @override
  String get reject => 'Kataa';

  @override
  String get requestAccepted => 'Ombi limekubaliwa';

  @override
  String get requestRejected => 'Ombi limekataliwa';

  @override
  String get failedToAccept => 'Imeshindwa kukubali';

  @override
  String get failedToReject => 'Imeshindwa kukataa';

  @override
  String get viewJob => 'Tazama Kazi';

  @override
  String get chatWithCustomer => 'Soga na Mteja';

  @override
  String jobLabel(Object number) {
    return 'Kazi $number';
  }

  @override
  String jobWithStatus(Object number, Object status) {
    return 'Kazi $number • $status';
  }

  @override
  String get requestRejectedBanner => 'Ombi Limekataliwa';

  @override
  String get requestCancelledBanner => 'Ombi Limeghairiwa';

  @override
  String failedToStartChat(Object error) {
    return 'Imeshindwa kuanzisha soga: $error';
  }

  @override
  String get statusPending => 'Inasubiri';

  @override
  String get statusAccepted => 'Imekubaliwa';

  @override
  String get statusRejected => 'Imekataliwa';

  @override
  String get statusCancelled => 'Imeghairiwa';

  @override
  String get filterAll => 'Zote';

  @override
  String get statTotal => 'Jumla';

  @override
  String get statPending => 'Inasubiri';

  @override
  String get statAccepted => 'Imekubaliwa';

  @override
  String get typing => 'anaandika…';

  @override
  String get sayHelloToStart => 'Sema habari kuanzisha mazungumzo';

  @override
  String get replyEllipsis => 'Jibu…';

  @override
  String get message => 'Ujumbe';

  @override
  String get attach => 'Ambatisha';

  @override
  String get send => 'Tuma';

  @override
  String get copy => 'Nakili';

  @override
  String get copied => 'Imenakiliwa';

  @override
  String get delete => 'Futa';

  @override
  String get forwarded => 'Imetumwa';

  @override
  String get deleted => 'Imefutwa';

  @override
  String get starred => 'Imewekwa nyota';

  @override
  String get removedFromStarred => 'Imeondolewa kwenye nyota';

  @override
  String get messagePinned => 'Ujumbe umebandikwa';

  @override
  String get messageUnpinned => 'Ujumbe umebanduliwa';

  @override
  String get deleteMessage => 'Futa ujumbe?';

  @override
  String deleteMessages(Object count) {
    return 'Futa jumbe $count?';
  }

  @override
  String get deleteForEveryone => 'Futa kwa wote';

  @override
  String get deleteForEveryoneSubtitle => 'Itaondolewa kwa nyote wawili';

  @override
  String get deleteForMe => 'Futa kwangu';

  @override
  String get deleteForMeSubtitle => 'Itaondolewa kwenye simu hii tu';

  @override
  String deleteEveryoneFailed(Object count) {
    return 'Jumbe $count hazikuweza kufutwa kwa wote.';
  }

  @override
  String get originalMessageUnavailable => 'Ujumbe halisi haupatikani tena.';

  @override
  String get fileTypeNotAllowed => 'Aina hii ya faili hairuhusiwi.';

  @override
  String fileTooLarge(Object limit) {
    return 'Faili ni kubwa mno. Kiwango cha juu ni $limit MB kwa aina hii.';
  }

  @override
  String get attachCamera => 'Kamera';

  @override
  String get attachPhotos => 'Picha';

  @override
  String get attachVideo => 'Video';

  @override
  String get attachDocument => 'Nyaraka';

  @override
  String get attachSizeHint => 'Picha 5 MB · Video 20 MB · Faili 15 MB';

  @override
  String get pinnedMessage => 'Ujumbe uliobandikwa';

  @override
  String pinnedXofY(Object i, Object n) {
    return 'Umebandikwa $i kati ya $n';
  }

  @override
  String get you => 'Wewe';

  @override
  String get mediaLinksDocs => 'Midia, viungo na nyaraka';

  @override
  String get starredMessages => 'Jumbe zenye nyota';

  @override
  String get mediaTab => 'Midia';

  @override
  String get docsTab => 'Nyaraka';

  @override
  String get linksTab => 'Viungo';

  @override
  String get noMedia => 'Hakuna midia';

  @override
  String get noDocuments => 'Hakuna nyaraka';

  @override
  String get noLinks => 'Hakuna viungo';

  @override
  String get noStarredMessages => 'Hakuna jumbe zenye nyota';

  @override
  String get file => 'Faili';

  @override
  String get customers => 'Wateja';

  @override
  String get archivedChats => 'Mazungumzo Yaliyohifadhiwa';

  @override
  String get viewActiveChats => 'Ona mazungumzo hai';

  @override
  String get viewArchivedChats => 'Ona mazungumzo yaliyohifadhiwa';

  @override
  String get searchCustomers => 'Tafuta wateja';

  @override
  String get filterUnread => 'Zisizosomwa';

  @override
  String filterUnreadCount(Object count) {
    return 'Zisizosomwa $count';
  }

  @override
  String get filterPinned => 'Zilizobandikwa';

  @override
  String get pinChat => 'Bandika mazungumzo';

  @override
  String get unpinChat => 'Bandua mazungumzo';

  @override
  String get archiveChat => 'Hifadhi mazungumzo';

  @override
  String get unarchiveChat => 'Ondoa kwenye hifadhi';

  @override
  String get deleteChat => 'Futa mazungumzo';

  @override
  String deleteChatWith(Object name) {
    return 'Futa mazungumzo na $name?';
  }

  @override
  String get deleteChatWarning => 'Jumbe na faili zote zitaondolewa kwa nyote wawili.';

  @override
  String get noMatchingConversations => 'Hakuna mazungumzo yanayolingana';

  @override
  String get noArchivedChats => 'Hakuna mazungumzo yaliyohifadhiwa';

  @override
  String get reply => 'Jibu';

  @override
  String get noConversationsYet => 'Hakuna mazungumzo bado';

  @override
  String get customersWillAppearHere => 'Wateja wataonekana hapa watakapokutumia ujumbe';

  @override
  String get today => 'Leo';

  @override
  String get yesterday => 'Jana';

  @override
  String sendingPercent(Object percent) {
    return 'Inatuma… $percent%';
  }

  @override
  String get photoEmoji => '📷 Picha';

  @override
  String get fileEmoji => '📁 Faili';

  @override
  String replyChip(Object sender, Object text) {
    return '↩ $sender: $text';
  }

  @override
  String get backTooltip => 'Rudi';

  @override
  String get refreshTooltip => 'Onyesha Upya';

  @override
  String get noCustomersYet => 'Hakuna wateja bado';

  @override
  String get customersWillAppear => 'Wateja wataonekana hapa watakapokutumia ujumbe';

  @override
  String get chatDeleted => 'Gumzo limefutwa';

  @override
  String get failedToDeleteChat => 'Imeshindwa kufuta gumzo';

  @override
  String get chatArchived => 'Gumzo limehifadhiwa';

  @override
  String get chatUnarchived => 'Gumzo limetolewa kwenye hifadhi';

  @override
  String get savedToGallery => 'Imehifadhiwa kwenye ghala lako';

  @override
  String get noAppToOpen => 'Hakuna programu iliyosakinishwa inayoweza kufungua aina hii ya faili.';

  @override
  String get photo => '📷 Picha';

  @override
  String get videoFile => '🎥 Video';

  @override
  String get attachment => '📎 Kiambatisho';

  @override
  String get forwardedLower => 'imetumwa';

  @override
  String get video => 'Video';

  @override
  String get couldNotOpenFile => 'Imeshindwa kufungua faili hii.';

  @override
  String get allowGalleryAccess => 'Ruhusu ufikiaji wa ghala kuhifadhi faili hii.';

  @override
  String get galleryPluginMissing => 'Programu-jalizi ya ghala haijasakinishwa kwenye toleo hili. Inafungua dirisha la kushiriki badala yake.';

  @override
  String get couldNotSaveToGallery => 'Imeshindwa kuhifadhi kwenye ghala.';

  @override
  String get couldNotPlayVideo => 'Imeshindwa kucheza video hii.';

  @override
  String get saveToGallery => 'Hifadhi kwenye ghala';

  @override
  String get share => 'Shiriki';

  @override
  String get messageDeleted => 'Ujumbe huu ulifutwa';

  @override
  String get notSentTapToRetry => 'Hautumwa · Gusa kujaribu tena';

  @override
  String errorTapToRetry(Object error) {
    return '$error · Gusa kujaribu tena';
  }

  @override
  String get saveShare => 'Hifadhi / shiriki';

  @override
  String get pin => 'Bandika';

  @override
  String get unpin => 'Bandua';

  @override
  String get forward => 'Tuma';

  @override
  String get star => 'Weka nyota';

  @override
  String get unstar => 'Ondoa nyota';

  @override
  String get save => 'Hifadhi';

  @override
  String get info => 'Maelezo';

  @override
  String get select => 'Chagua';

  @override
  String get forwardMessageTo => 'Tuma ujumbe kwa…';

  @override
  String forwardMessagesTo(Object count) {
    return 'Tuma jumbe $count kwa…';
  }

  @override
  String get search => 'Tafuta';

  @override
  String get noChatsToForwardTo => 'Hakuna mazungumzo ya kutumia';

  @override
  String get sendingShort => 'Inatuma…';

  @override
  String get messageInfo => 'Maelezo ya ujumbe';

  @override
  String get couldNotLoadInfo => 'Imeshindwa kupakia maelezo';

  @override
  String get read => 'Imesomwa';

  @override
  String get delivered => 'Imefikishwa';

  @override
  String get sent => 'Imetumwa';

  @override
  String reactionsCount(Object count) {
    return 'Miitikio · $count';
  }

  @override
  String get online => 'Mtandaoni';

  @override
  String get offline => 'Nje ya mtandao';

  @override
  String get youAreOnline => 'Uko mtandaoni';

  @override
  String get youAreOffline => 'Uko nje ya mtandao';

  @override
  String get lastSeen => 'Alionekana hivi karibuni';

  @override
  String get fundiDashboard => 'Dashibodi';

  @override
  String get welcomeFundi => 'Karibu Fundi';

  @override
  String get manageServicesPosts => 'Simamia huduma, machapisho na maombi yako yote mahali pamoja.';

  @override
  String get stayConnected => 'Endelea Kuunganishwa';

  @override
  String get getNotifications => 'Pokea arifa za papo hapo za maombi mapya na masasisho.';

  @override
  String get getStarted => 'Anza';

  @override
  String get next => 'Endelea';

  @override
  String get skip => 'Ruka';

  @override
  String get totalRequests => 'Jumla ya Maombi';

  @override
  String get pending => 'Yanayosubiri';

  @override
  String get completed => 'Yaliyokamilika';

  @override
  String get myPosts => 'Machapisho';

  @override
  String get noPosts => 'Hakuna machapisho bado.';

  @override
  String get createPost => 'Unda chapisho lako la kwanza';

  @override
  String get createPostTitle => 'Unda Chapisho';

  @override
  String get editPostTitle => 'Hariri Chapisho';

  @override
  String get postCreated => 'Chapisho limeundwa';

  @override
  String get postUpdated => 'Chapisho limesasishwa';

  @override
  String get postDeleted => 'Chapisho limefutwa';

  @override
  String get deletePost => 'Futa Chapisho';

  @override
  String get filterByTitleContent => 'Chuja kwa kichwa au maudhui...';

  @override
  String get portfolio => 'Kazi Zangu';

  @override
  String get noPortfolio => 'Hakuna kazi zilizowekwa.';

  @override
  String get addPortfolio => 'Ongeza kazi yako ya kwanza';

  @override
  String get addPortfolioItem => 'Ongeza Kazi';

  @override
  String get editPortfolioItem => 'Hariri Kazi';

  @override
  String get itemAdded => 'Kazi imeongezwa';

  @override
  String get itemUpdated => 'Kazi imesasishwa';

  @override
  String get itemDeleted => 'Kazi imefutwa';

  @override
  String get deletePortfolioItem => 'Futa Kazi';

  @override
  String get filterByDescription => 'Chuja kwa maelezo...';

  @override
  String get customer => 'Mteja';

  @override
  String get service => 'Huduma';

  @override
  String get description => 'Maelezo';

  @override
  String get aboutUs => 'Kuhusu Sisi';

  @override
  String get aboutFundiApp => 'Kuhusu NETSAF FUNDI APP';

  @override
  String get terms => 'Vigezo na Masharti';

  @override
  String get faq => 'Maswali Yanayoulizwa Mara kwa Mara';

  @override
  String get contactUs => 'Wasiliana Nasi';

  @override
  String get noContent => 'Hakuna maudhui yanayopatikana.';

  @override
  String get getInTouch => 'Wasiliana Nasi';

  @override
  String get website => 'Tovuti';

  @override
  String get phoneNumbers => 'Namba za Simu';

  @override
  String get noFaqs => 'Hakuna maswali yanayopatikana.';

  @override
  String get settingsPreferences => 'Mapendeleo';

  @override
  String get settingsInformation => 'Taarifa';

  @override
  String get settingsAccount => 'Akaunti';

  @override
  String get settingsDarkMode => 'Hali ya Giza';

  @override
  String get settingsDarkOn => 'Mandhari ya giza imewashwa';

  @override
  String get settingsLightOn => 'Mandhari ya mwanga imewashwa';

  @override
  String get pushNotifications => 'Arifa za Kipush';

  @override
  String get receiveAlerts => 'Pokea tahadhari za maombi mapya na masasisho.';

  @override
  String get viewNotifications => 'Tazama Arifa';

  @override
  String get seeAllNotifications => 'Tazama arifa zako zote mahali pamoja.';

  @override
  String get languageEnglish => 'Kiingereza';

  @override
  String get languageSwahili => 'Kiswahili';

  @override
  String get logoutConfirmation => 'Je, una uhakika unataka kutoka?';

  @override
  String get logoutConfirmTitle => 'Toka?';

  @override
  String get logoutConfirmMessage => 'Utahitaji kuingia tena ili kufikia akaunti yako.';

  @override
  String get deleteAccountConfirmation => 'Je, una uhakika unataka kufuta akaunti yako? Kitendo hiki hakiwezi kutenduliwa.';

  @override
  String get couldNotDeleteAccount => 'Imeshindwa kufuta akaunti.';

  @override
  String get profileUpdated => 'Wasifu umesasishwa kikamilifu.';

  @override
  String get tapToChangePhoto => 'Gusa kubadilisha picha';

  @override
  String get nameRequired => 'Jina linahitajika';

  @override
  String get nidaNumber => 'Namba ya NIDA';

  @override
  String get nidaHelperText => 'Imewekwa wakati wa usajili. Wasiliana na msaada kubadilisha.';

  @override
  String get verifiedLabel => '✓ IMETHIBITISHWA';

  @override
  String get selectAtLeastOneService => 'Chagua huduma moja angalau';

  @override
  String get editServices => 'Badilisha Huduma';

  @override
  String get noServicesAvailable => 'Hakuna huduma zinazopatikana';

  @override
  String get servicesUpdated => 'Huduma zimesasishwa kikamilifu.';

  @override
  String get typeAreaOrPickOnMap => 'Andika eneo au chagua kwenye ramani';

  @override
  String get pickOnMap => 'Chagua kwenye ramani';

  @override
  String get locationSetOnMap => 'Mahali pamewekwa kwenye ramani';

  @override
  String get homeDefaultName => 'Fundi';

  @override
  String get homeNotificationsSubtitle => 'Pata taarifa mpya za kazi na ujumbe wako';

  @override
  String get homeNotificationsEmptyHint => 'Utaona taarifa kuhusu kazi, maombi na ujumbe wako hapa.';

  @override
  String get homeNotificationFallback => 'Arifa';

  @override
  String get viewJobDetails => 'Tazama maelezo ya kazi';

  @override
  String get jobDialogClose => 'Funga';

  @override
  String get jobStatusOnProgress => 'Inaendelea';

  @override
  String get jobStatusCompleted => 'Imekamilika';

  @override
  String get jobsLoadFailed => 'Imeshindikana kupakia kazi. Tafadhali jaribu tena.';

  @override
  String get jobChatUnavailable => 'Imeshindikana kufungua mazungumzo. Tafadhali jaribu tena.';

  @override
  String get privacyPolicy => 'Sera ya Faragha';

  @override
  String get ok => 'Sawa';

  @override
  String get pickLocationOnMap => 'Chagua mahali kwenye ramani';

  @override
  String get searchAreaHint => 'Tafuta eneo, mtaa, au alama…';

  @override
  String get gettingAddress => 'Inapata anwani…';

  @override
  String get tapMapToSelectLocation => 'Gusa ramani kuchagua mahali';

  @override
  String get useThisLocation => 'Tumia mahali hapa';

  @override
  String get selectedLocation => 'Mahali palipochaguliwa';

  @override
  String get zoomIn => 'Kuza';

  @override
  String get zoomOut => 'Punguza';

  @override
  String get noNotificationsYet => 'Hakuna arifa bado';

  @override
  String get unreadNotifications => 'arifa ambazo hazijasomwa';

  @override
  String get noNewNotifications => 'Hakuna arifa mpya';

  @override
  String get notification => 'Arifa';

  @override
  String get markAllAsRead => 'Weka zote kuwa zimesomwa';

  @override
  String get noMessagesYet => 'Hakuna ujumbe bado';

  @override
  String get typeAMessage => 'Andika ujumbe...';

  @override
  String get messageCopied => 'Ujumbe umenakiliwa';

  @override
  String get failedToSend => 'Imeshindwa kutuma ujumbe';

  @override
  String get failedToSendImage => 'Imeshindwa kutuma picha';

  @override
  String get failedToSendFile => 'Imeshindwa kutuma faili';

  @override
  String get deleteMessageConfirmation => 'Futa ujumbe huu?';

  @override
  String get selectImage => 'Chagua picha';

  @override
  String get image => 'Picha';

  @override
  String get voiceMessage => 'Ujumbe wa sauti';

  @override
  String get startChattingWithFundis => 'Anza kuzungumza na wateja walio karibu nawe';

  @override
  String get viewProfile => 'Tazama Wasifu';

  @override
  String get clearChat => 'Futa Gumzo Lote';

  @override
  String get blockUser => 'Mzuie Mtumiaji';

  @override
  String get camera => 'Kamera';

  @override
  String get gallery => 'Ghala';

  @override
  String get document => 'Hati';

  @override
  String get recordVoice => 'Rekodi sauti';

  @override
  String get stopRecording => 'Acha kurekodi';

  @override
  String get downloadFile => 'Pakua Faili';

  @override
  String get deleteFile => 'Futa Faili';

  @override
  String get deleteConversation => 'Futa Mazungumzo';

  @override
  String get deleteConversationConfirmation => 'Una uhakika unataka kufuta mazungumzo yote? Kitendo hiki hakiwezi kutenduliwa.';

  @override
  String get conversationDeleted => 'Mazungumzo yamefutwa';

  @override
  String get fileDownloaded => 'Faili imepakuliwa kwa mafanikio';

  @override
  String get fileDeleted => 'Faili imefutwa kwa mafanikio';

  @override
  String get downloadFailed => 'Imeshindwa kupakua faili';

  @override
  String get permissionDenied => 'Ruhusa imekataliwa';

  @override
  String get storagePermissionDenied => 'Ruhusa ya hifadhi imekataliwa';

  @override
  String get photosPermissionDenied => 'Ruhusa ya picha imekataliwa';

  @override
  String get filterTiles => 'Chuja vipengele...';

  @override
  String get noMatchingTiles => 'Hakuna vipengele vinavyolingana';

  @override
  String get noMatchingItems => 'Hakuna vitu vinavyolingana';

  @override
  String get add => 'Ongeza';

  @override
  String get update => 'Sasisha';

  @override
  String get create => 'Unda';

  @override
  String get call => 'Piga Simu';

  @override
  String get areYouSure => 'Una uhakika?';

  @override
  String get selectServicesDialogTitle => 'Chagua Huduma';

  @override
  String get open => 'Fungua';

  @override
  String get openFile => 'Fungua Faili';

  @override
  String get inProgress => 'Inaendelea';

  @override
  String get markComplete => 'Weka Kuwa Imekamilika';

  @override
  String get requestCompleted => 'Ombi limekamilika';

  @override
  String get completeRequest => 'Kamilisha Ombi';

  @override
  String get completeConfirmation => 'Una uhakika unataka kuweka ombi hili kuwa limekamilika?';

  @override
  String get completedSuccess => 'Ombi limekamilika kwa mafanikio!';

  @override
  String get failedToComplete => 'Imeshindwa kukamilisha ombi';

  @override
  String get startWork => 'Anza Kazi';

  @override
  String get requestInProgress => 'Ombi linaendelea';

  @override
  String get accepted => 'Limekubaliwa';

  @override
  String get rejected => 'Limekataliwa';

  @override
  String get cancelled => 'Limeghairiwa';

  @override
  String get filterByStatus => 'Chuja kwa hali';

  @override
  String get all => 'Yote';

  @override
  String get noRequestsMatchFilter => 'Hakuna maombi yanayolingana na kichujio';

  @override
  String get subscriptions => 'Usajili';

  @override
  String get mySubscriptions => 'Usajili Wangu';

  @override
  String get subscriptionStatus => 'Hali ya Usajili';

  @override
  String get choosePlan => 'Chagua Mpango Wako';

  @override
  String get selectPlan => 'Chagua mpango wa usajili unaokufaa';

  @override
  String get continueToPayment => 'Endelea kwenye Malipo';

  @override
  String get paymentMethods => 'Njia za Malipo';

  @override
  String get choosePaymentMethod => 'Chagua Njia ya Malipo';

  @override
  String get selectedPlan => 'Mpango Uliochaguliwa';

  @override
  String get paymentReference => 'Kumbukumbu ya Malipo';

  @override
  String get paymentReferenceHint => 'mf., MPESA-123456';

  @override
  String get notes => 'Maelezo';

  @override
  String get notesHint => 'Taarifa nyingine yoyote...';

  @override
  String get uploadPaymentProof => 'Pakia Uthibitisho wa Malipo';

  @override
  String get tapToUpload => 'Gusa kupakia uthibitisho wa malipo';

  @override
  String get paymentProofFormats => 'JPG, PNG, au PDF';

  @override
  String get paymentInstructions => 'Maelekezo ya Malipo';

  @override
  String sendAmountTo(Object amount) {
    return 'Tuma $amount kwa:';
  }

  @override
  String get account => 'Akaunti';

  @override
  String get submitSubscription => 'Wasilisha Usajili';

  @override
  String get subscriptionCreated => 'Usajili Umeundwa!';

  @override
  String get subscriptionCreatedMessage => 'Ombi lako la usajili limeundwa kwa mafanikio.';

  @override
  String get waitForApproval => 'Tafadhali subiri idhini ya msimamizi. Utaarifiwa usajili wako utakapoidhinishwa.';

  @override
  String get goToDashboard => 'Nenda kwenye Dashibodi';

  @override
  String get renewNow => 'Huisha Sasa';

  @override
  String get subscribeNow => 'Jisajili Sasa';

  @override
  String get subscriptionExpired => 'Usajili Umeisha';

  @override
  String get subscriptionPending => 'Inasubiri Idhini';

  @override
  String get subscriptionActive => 'Hai';

  @override
  String get subscriptionInactive => 'Haifanyi kazi';

  @override
  String daysRemaining(Object days) {
    return 'Siku $days zimebaki';
  }

  @override
  String expiresOn(Object date) {
    return 'Inaisha: $date';
  }

  @override
  String validUntil(Object date) {
    return 'Inatumika hadi: $date';
  }

  @override
  String get noSubscriptions => 'Hakuna usajili bado';

  @override
  String get noInvoices => 'Hakuna ankara zinazopatikana';

  @override
  String invoiceNumber(Object number) {
    return 'Ankara #$number';
  }

  @override
  String get invoiceStatus => 'Hali';

  @override
  String get viewInvoice => 'Tazama Ankara';

  @override
  String get downloadPdf => 'Pakua PDF';

  @override
  String get subscriptionHistory => 'Historia ya Usajili';

  @override
  String get paid => 'Imelipwa';

  @override
  String get unpaid => 'Haijalipwa';

  @override
  String get yourSubscriptionHasExpired => 'Usajili wako umeisha. Tafadhali huisha ili kuendelea.';

  @override
  String get subscriptionPendingApproval => 'Usajili wako unasubiri idhini. Tafadhali subiri.';

  @override
  String get subscribeToUnlock => 'Jisajili ili kufungua huduma zote za Fundi.';

  @override
  String get rateCards => 'Kadi za Bei';

  @override
  String get subscriptionDetails => 'Maelezo ya Usajili';

  @override
  String get invoiceDetails => 'Maelezo ya Ankara';

  @override
  String get activePlan => 'Mpango Unaotumika';

  @override
  String get amountPaid => 'Kiasi Kilicholipwa';

  @override
  String get paymentMethod => 'Njia ya Malipo';

  @override
  String get paymentReferenceLabel => 'Kumbukumbu ya Malipo';

  @override
  String get approvedAt => 'Iliidhinishwa Tarehe';

  @override
  String get approvedBy => 'Iliidhinishwa Na';

  @override
  String get adminNotes => 'Maelezo ya Msimamizi';

  @override
  String get noNotifications => 'Hakuna Arifa';

  @override
  String get allCaughtUp => 'Umemaliza zote!';

  @override
  String get markAllRead => 'Weka Zote Zimesomwa';

  @override
  String get loadingNotifications => 'Inapakia arifa...';

  @override
  String get viewAllNotifications => 'Tazama Arifa Zote';

  @override
  String get notificationSettings => 'Mipangilio ya Arifa';

  @override
  String get invoices => 'Ankara';

  @override
  String get certificate => 'Cheti';

  @override
  String approvedOn(Object date) {
    return 'Iliidhinishwa tarehe $date';
  }

  @override
  String startedOnDate(Object date) {
    return 'Ilianza: $date';
  }

  @override
  String createdOnDate(Object date) {
    return 'Iliundwa: $date';
  }

  @override
  String paidOn(Object date) {
    return 'Ililipwa: $date';
  }

  @override
  String dueOn(Object date) {
    return 'Inapaswa kulipwa: $date';
  }

  @override
  String subscriptionReference(Object id) {
    return 'Usajili #$id';
  }

  @override
  String get plan => 'Mpango';

  @override
  String get status => 'Hali';

  @override
  String get download => 'Pakua';

  @override
  String get openPdf => 'Fungua PDF';

  @override
  String get themeLabel => 'Mandhari';

  @override
  String get themeLight => 'Mwanga';

  @override
  String get themeDark => 'Giza';

  @override
  String get backToApp => 'Rudi kwenye programu';

  @override
  String get regBack => 'Rudi';

  @override
  String get regContinue => 'Endelea';

  @override
  String regStepOf(Object current, Object total) {
    return 'Hatua $current ya $total';
  }

  @override
  String get regCreateAccountTitle => 'Fungua akaunti yako';

  @override
  String get regCreateAccountSubtitle => 'Tutatuma msimbo kwenye simu yako ili kuithibitisha.';

  @override
  String get regFullName => 'Jina kamili';

  @override
  String get regPhoneHint => 'Namba ya simu';

  @override
  String get regEmailOptional => 'Barua pepe (si lazima)';

  @override
  String get regPasswordHint => 'Nenosiri (angalau herufi 8)';

  @override
  String get regConfirmPasswordHint => 'Thibitisha nenosiri';

  @override
  String get regPhotoOptional => 'Picha (si lazima)';

  @override
  String get regChooseGallery => 'Chagua kutoka ghala';

  @override
  String get regTakePhoto => 'Piga picha';

  @override
  String get regRemovePhoto => 'Ondoa picha';

  @override
  String get regSearchCountry => 'Tafuta nchi...';

  @override
  String get regNoCountryFound => 'Hakuna nchi iliyopatikana';

  @override
  String get regNameRequired => 'Jina linahitajika';

  @override
  String get regPhoneRequired => 'Namba ya simu inahitajika';

  @override
  String get regPhoneInvalidTz => 'Weka namba sahihi ya Tanzania (mf. 0682 131 178)';

  @override
  String get regPhoneInvalid => 'Weka namba sahihi ya simu';

  @override
  String get regEmailInvalid => 'Weka barua pepe sahihi';

  @override
  String get regPasswordMin => 'Angalau herufi 8';

  @override
  String get regPasswordMismatch => 'Manenosiri hayalingani';

  @override
  String get regIdentityTitle => 'Thibitisha utambulisho wako';

  @override
  String get regIdentitySubtitle => 'Hutumiwa na timu yetu pekee kuidhinisha akaunti yako.';

  @override
  String get regIdNida => 'NIDA';

  @override
  String get regIdLicense => 'Leseni ya udereva';

  @override
  String get regIdVoter => 'Kitambulisho cha Mpiga Kura (KURA)';

  @override
  String get regNidaHint => 'Namba ya NIDA (tarakimu 20)';

  @override
  String get regVoterHint => 'Namba ya Mpiga Kura (tarakimu 12)';

  @override
  String get regLicenseHint => 'Namba ya leseni (angalau tarakimu 10)';

  @override
  String get regEnterId => 'Weka namba ya kitambulisho';

  @override
  String get regNidaLen => 'NIDA lazima iwe tarakimu 20 kamili';

  @override
  String get regVoterLen => 'Namba ya Mpiga Kura lazima iwe tarakimu 12 kamili';

  @override
  String get regLicenseLen => 'Leseni lazima iwe angalau tarakimu 10';

  @override
  String get regAddIdPhoto => 'Gusa kuongeza picha ya kitambulisho chako (si lazima)';

  @override
  String get regFingerprintTitle => 'Alama ya kidole kwa wino';

  @override
  String get regFingerprintHeadIdle => 'Weka kidole chako';

  @override
  String get regFingerprintHeadDone => 'Alama ya kidole imechukuliwa';

  @override
  String get regFingerprintDescIdle => 'Gusa na bonyeza eneo lililo hapa chini kupiga alama ya kidole chako.';

  @override
  String get regFingerprintDescDone => 'Alama ya kidole chako imechukuliwa. Gusa kitufe kilicho hapa chini kuendelea.';

  @override
  String get regFingerprintChipIdle => 'Gusa hapa';

  @override
  String get regFingerprintChipDone => 'Tayari';

  @override
  String get regFingerprintStamp => 'Gusa kupiga alama';

  @override
  String get regFingerprintScanning => 'Inachukua…';

  @override
  String get regFingerprintSubmit => 'Wasilisha na endelea';

  @override
  String get regFingerprintRetry => 'Jaribu tena';

  @override
  String get regFingerprintSaveFailed => 'Imeshindwa kuhifadhi alama ya kidole.';

  @override
  String get regFaceTitle => 'Kupiga picha ya uso';

  @override
  String get regFaceOpening => 'Inafungua kamera…';

  @override
  String get regFacePosition => 'Weka uso wako ndani ya fremu';

  @override
  String get regFaceNone => 'Hakuna uso uliogunduliwa';

  @override
  String get regFaceCloser => 'Sogea karibu';

  @override
  String get regFaceFarther => 'Rudi nyuma kidogo';

  @override
  String get regFaceHold => 'Tulia…';

  @override
  String get regFaceConfirmPhoto => 'Thibitisha picha yako';

  @override
  String get regFaceSaving => 'Inahifadhi…';

  @override
  String get regFaceUnavailable => 'Kamera haipatikani';

  @override
  String get regFaceNoCamera => 'Hakuna kamera kwenye kifaa hiki.';

  @override
  String regFaceOpenFailed(Object error) {
    return 'Imeshindwa kufungua kamera: $error';
  }

  @override
  String regFaceCaptureFailed(Object error) {
    return 'Imeshindwa kupiga picha: $error';
  }

  @override
  String get regFaceSaveFailed => 'Imeshindwa kuhifadhi picha ya uso.';

  @override
  String regFaceSubmitFailed(Object error) {
    return 'Uwasilishaji umeshindwa: $error';
  }

  @override
  String regFaceFallbackFailed(Object error) {
    return 'Kamera mbadala imeshindwa: $error';
  }

  @override
  String get regFaceCapturing => 'Inapiga picha…';

  @override
  String get regFaceCaptureNow => 'Piga sasa';

  @override
  String get regFaceRetake => 'Piga tena';

  @override
  String get regFaceConfirm => 'Thibitisha';

  @override
  String get regFaceSystemCamera => 'Tumia kamera ya mfumo';

  @override
  String get regKinTitle => 'Mtu wa dharura';

  @override
  String get regKinSubtitle => 'Tuwasiliane na nani wakati wa dharura?';

  @override
  String get regKinRelationship => 'Uhusiano (mf. Mwenzi, Mzazi, Ndugu)';

  @override
  String get regKinRelationRequired => 'Uhusiano unahitajika';

  @override
  String get regReviewTitle => 'Kagua na Wasilisha';

  @override
  String get regReviewHeading => 'Tafadhali kagua taarifa za usajili wako';

  @override
  String get regCompletedSteps => 'Hatua zilizokamilika';

  @override
  String get regAccountCreated => 'Akaunti imefunguliwa';

  @override
  String get regIdentityVerified => 'Utambulisho umehifadhiwa';

  @override
  String get regFingerprintEnrolled => 'Alama ya kidole imechukuliwa';

  @override
  String get regFaceEnrolled => 'Uso umechukuliwa';

  @override
  String get regKinSaved => 'Mtu wa dharura amehifadhiwa';

  @override
  String get regRelationship => 'Uhusiano';

  @override
  String get regSubmit => 'Wasilisha usajili';

  @override
  String get regBackToStep5 => 'Rudi hatua ya 5';

  @override
  String get regSubmittedTitle => 'Usajili umewasilishwa!';

  @override
  String get regSubmittedBody => 'Akaunti yako inasubiri uthibitisho wa msimamizi. Utapokea SMS itakapoidhinishwa.';

  @override
  String get regSubmitFailed => 'Uwasilishaji umeshindwa. Tafadhali jaribu tena.';

  @override
  String get regSessionExpired => 'Kipindi cha usajili kimeisha. Tafadhali anza upya.';

  @override
  String get jobs => 'Kazi';

  @override
  String get tickets => 'Tiketi';

  @override
  String get downloads => 'Vipakuliwa';

  @override
  String get subscription => 'Usajili';

  @override
  String get viewAll => 'Tazama Zote';

  @override
  String get viewAllShort => 'Tazama zote';

  @override
  String get latestRequests => 'Maombi ya Hivi Karibuni';

  @override
  String get activeJobs => 'Kazi Zinazoendelea';

  @override
  String get openTickets => 'Tiketi Zilizo Wazi';

  @override
  String get noActiveJobs => 'Hakuna kazi zinazoendelea';

  @override
  String get noOpenTickets => 'Hakuna tiketi zilizo wazi';

  @override
  String get noJobsFound => 'Hakuna kazi zilizopatikana';

  @override
  String get noTicketsFound => 'Hakuna tiketi zilizopatikana';

  @override
  String get searchJobsHint => 'Tafuta namba ya kazi, mteja, huduma...';

  @override
  String get searchTicketsHint => 'Tafuta tiketi, kazi, mteja, huduma...';

  @override
  String get subscriptionComingSoonTitle => 'Usajili';

  @override
  String get subscriptionComingSoonBody => 'Toleo la Premium — Linakuja hivi karibuni 🚀\nFungua huduma zaidi na ukuze biashara yako.';

  @override
  String get pendingStatus => 'INASUBIRI';

  @override
  String get onProgressStatus => 'INAENDELEA';

  @override
  String get completedStatus => 'IMEKAMILIKA';

  @override
  String get jobDetails => 'Maelezo ya Kazi';

  @override
  String get ticketDetails => 'Maelezo ya Tiketi';

  @override
  String get noTicket => 'Hakuna tiketi';

  @override
  String ticketsCount(Object count) {
    return 'Tiketi ($count)';
  }

  @override
  String get noTicketsForJob => 'Hakuna tiketi za kazi hii';

  @override
  String get downloadTicket => 'Pakua Tiketi';

  @override
  String downloadingTicket(Object number) {
    return 'Inapakua tiketi $number...';
  }

  @override
  String get jobNumber => 'Namba ya kazi';

  @override
  String get ticketNumber => 'Namba ya tiketi';

  @override
  String get title => 'Kichwa';

  @override
  String get category => 'Kategoria';

  @override
  String get requestDescription => 'Maelezo ya ombi';

  @override
  String get started => 'Ilianza';

  @override
  String get completedLabel => 'Imekamilika';

  @override
  String get jobStatus => 'Hali ya kazi';

  @override
  String get ticketStatus => 'Hali ya tiketi';

  @override
  String get created => 'Iliundwa';

  @override
  String get areYouSureDeleteMessage => 'Una uhakika unataka kufuta ujumbe huu?';

  @override
  String get filterOnProgress => 'Inaendelea';

  @override
  String get filterCompleted => 'Imekamilika';

  @override
  String get payments => 'Malipo';

  @override
  String get myPortfolio => 'Kazi Zangu';

  @override
  String get noPostsYet => 'Hakuna Machapisho Bado';

  @override
  String get uploadPhotosToShowcase => 'Pakia picha za kazi zako kuonyesha ujuzi wako.';

  @override
  String get newPortfolioPost => 'Chapisho Jipya la Kazi';

  @override
  String get tapToSelectImages => 'Gusa kuchagua picha';

  @override
  String get addMoreImages => 'Ongeza picha zaidi';

  @override
  String get post => 'Chapisha';

  @override
  String get deletePostTitle => 'Futa Chapisho?';

  @override
  String get deletePostConfirmation => 'Una uhakika unataka kuondoa chapisho hili lote?';

  @override
  String get editImages => 'Hariri Picha';

  @override
  String get myBalance => 'Salio Langu';

  @override
  String get earnings => 'Mapato';

  @override
  String get reports => 'Ripoti';

  @override
  String get recentJobs => 'Kazi za Hivi Karibuni';

  @override
  String get recentTickets => 'Tiketi za Hivi Karibuni';

  @override
  String get noJobsYet => 'Hakuna kazi bado';

  @override
  String get noTicketsYet => 'Hakuna tiketi bado';

  @override
  String get comingSoonTitle => 'Inakuja Hivi Karibuni';

  @override
  String get comingSoonBody => 'Huduma hii inakuja hivi karibuni 🚀\nEndelea kufuatilia masasisho.';

  @override
  String pendingCount(Object count) {
    return '$count Yanasubiri';
  }

  @override
  String get acceptedStatus => 'LIMEKUBALIWA';

  @override
  String get rejectedStatus => 'LIMEKATALIWA';

  @override
  String get cancelledStatus => 'LIMEGHAIRIWA';
}
