// src/pages/technicians/technicianslang.js

export const techniciansTranslations = {
    en: {
        // ── Common ────────────────────────────────────────────────
        'tech.common.refresh': 'Refresh',
        'tech.common.cancel':  'Cancel',
        'tech.common.close':   'Close',
        'tech.common.back':    'Back to List',
        'tech.common.na':      'N/A',
        'tech.common.unknown': 'Unknown',
        'tech.common.yes':     'Yes',
        'tech.common.no':      'No',

        // ── Verification statuses ─────────────────────────────────
        'tech.status.verified': 'Verified',
        'tech.status.approved': 'Approved',
        'tech.status.pending':  'Pending',
        'tech.status.rejected': 'Rejected',

        // ── Registration ──────────────────────────────────────────
        'tech.reg.registered': 'Registered',
        'tech.reg.incomplete': 'Incomplete',
        'tech.reg.step':       'Step {step}/6',

        // ── Access / Errors ───────────────────────────────────────
        'tech.accessDenied': 'You do not have permission to view technician details.',
        'tech.notFound':     'Technician not found.',
        'tech.loadFailed':   'Failed to load technician.',
        'tech.invalidDate':  'Invalid date',

        // ── Header actions ────────────────────────────────────────
        'tech.action.approveTechnician': 'Approve Technician',

        // ── Pending banner ────────────────────────────────────────
        'tech.pending.banner': 'This Fundi has {n} pending change request(s) waiting for review.',

        // ── Profile header ────────────────────────────────────────
        'tech.profile.jobsCount':  '({n} jobs)',
        'tech.profile.experience': 'Experience:',
        'tech.profile.years':      '{n} years',
        'tech.profile.perHour':    '{rate} TZS/hr',

        // ── Sections ──────────────────────────────────────────────
        'tech.section.bio':                 'Bio',
        'tech.section.identification':      'Identification',
        'tech.section.biometrics':          'Biometric Verification',
        'tech.section.services':            'Services',
        'tech.section.location':            'Location',
        'tech.section.portfolio':           'Portfolio ({n})',
        'tech.section.subscriptionHistory': 'Subscription History',
        'tech.section.account':             'Account',
        'tech.section.payment':             'Payout Account',
        'tech.section.locationChanges':     'Location Change Requests',
        'tech.section.serviceChanges':      'Service Change Requests',

        // ── Bio ───────────────────────────────────────────────────
        'tech.bio.empty': 'No bio provided.',

        // ── Identification ────────────────────────────────────────
        'tech.id.nida':               'NIDA:',
        'tech.id.documentType':       'Document Type:',
        'tech.id.verificationStatus': 'Verification Status:',
        'tech.id.documentLabel':      'ID Document:',
        'tech.id.noDocuments':        'No ID documents uploaded yet.',

        // ── Biometrics ────────────────────────────────────────────
        'tech.bio.view':               'View',
        'tech.bio.hide':               'Hide',
        'tech.bio.fingerprint':        'Fingerprint',
        'tech.bio.face':               'Face',
        'tech.bio.enrolled':           'Enrolled',
        'tech.bio.notEnrolled':        'Not enrolled',
        'tech.bio.faceCapture':        'Face Capture',
        'tech.bio.fingerprintCapture': 'Fingerprint Data',
        'tech.bio.capturedAt':         'Captured At',
        'tech.bio.nextOfKin':          'Next of Kin',
        'tech.bio.name':               'Name:',
        'tech.bio.phone':              'Phone:',
        'tech.bio.relationship':       'Relationship:',
        'tech.bio.loadFailed':         'Failed to load biometric data.',
        'tech.bio.noBiometrics':       'No biometric data captured.',
        'tech.bio.copy':               'Copy',
        'tech.bio.copied':             'Copied to clipboard.',
        'tech.bio.copyFailed':         'Could not copy.',
        'tech.bio.thumb':              'Thumb Photo',
        'tech.bio.hand':               'Hand:',
        'tech.bio.hand.left':          'Left',
        'tech.bio.hand.right':         'Right',
        'tech.bio.liveness':           'Liveness Frames',
        'tech.bio.action.left':        'Turn left',
        'tech.bio.action.right':       'Turn right',
        'tech.bio.action.blink':       'Blink',

        // ── Services ──────────────────────────────────────────────
        'tech.service.none': 'No services assigned.',

        // ── Location ──────────────────────────────────────────────
        'tech.location.area':         'Area:',
        'tech.location.coordinates':  'Coordinates:',
        'tech.location.lastUpdate':   'Last Location Update:',
        'tech.location.lastActivity': 'Last Activity:',
        'tech.location.live':         'Live GPS:',
        'tech.location.liveUpdated':  'Live GPS Updated:',
        'tech.location.presence':     'Presence:',
        'tech.location.online':       'Online',
        'tech.location.offline':      'Offline',

        // ── Account ───────────────────────────────────────────────
        'tech.account.status':        'Account Status:',
        'tech.account.active':        'Active:',
        'tech.account.phoneVerified': 'Phone Verified:',
        'tech.account.emailVerified': 'Email Verified:',
        'tech.account.language':      'Language:',
        'tech.account.joined':        'Registered On:',
        'tech.account.lastLogin':     'Last Login:',
        'tech.account.lastDevice':    'Last Device:',
        'tech.account.lastIp':        'Last IP:',
        'tech.account.locked':        'Locked Until:',

        // ── Payout account ────────────────────────────────────────
        'tech.payment.none':          'No payout account added.',
        'tech.payment.type':          'Type:',
        'tech.payment.provider':      'Provider:',
        'tech.payment.accountName':   'Account Name:',
        'tech.payment.accountNumber': 'Account Number:',
        'tech.payment.updated':       'Updated:',
        'tech.payment.masked':        'Number is masked. You need the "view payout account" permission to see it in full.',
        'tech.payment.type.bank':     'Bank account',
        'tech.payment.type.lipa':     'Lipa number',
        'tech.payment.type.mobile':   'Mobile money',

        // ── Change requests (service + location) ──────────────────
        'tech.change.none':            'No requests.',
        'tech.change.reason':          'Reason:',
        'tech.change.rejectionReason': 'Rejection reason:',
        'tech.change.requestedOn':     'Requested:',
        'tech.change.reviewedOn':      'Reviewed:',
        'tech.change.reviewedBy':      'Reviewed by:',
        'tech.change.current':         'Current:',
        'tech.change.requested':       'Requested:',
        'tech.change.distance':        'Distance:',
        'tech.change.km':              '{n} km',
        'tech.change.openMap':         'Open map',
        'tech.change.added':           'Add:',
        'tech.change.removed':         'Remove:',
        'tech.change.blocked':         'Blocked',
        'tech.change.blockedServices': 'Blocked services:',
        'tech.change.approve':         'Approve',
        'tech.change.reject':          'Reject',
        'tech.change.unblock':         'Unblock',
        'tech.change.title.approve':   'Approve Request',
        'tech.change.title.reject':    'Reject Request',
        'tech.change.title.unblock':   'Unblock Location',
        'tech.change.msg.approve':     'The requested changes will be applied to this Fundi.',
        'tech.change.msg.reject.service':  'Services in this request will be blocked for this Fundi.',
        'tech.change.msg.reject.location': 'The requested place will be blocked for this Fundi.',
        'tech.change.msg.unblock':     'This place will be allowed again for this Fundi.',
        'tech.change.reasonLabel':     'Rejection reason (min 5 characters)',
        'tech.change.reasonMin':       'Enter a reason of at least 5 characters.',
        'tech.change.processing':      'Processing...',
        'tech.change.success.approve': 'Request approved.',
        'tech.change.success.reject':  'Request rejected.',
        'tech.change.success.unblock': 'Location unblocked.',
        'tech.change.failed':          'The action failed. Please try again.',

        // ── Subscription ──────────────────────────────────────────
        'tech.sub.plan':          'Plan: {name}',
        'tech.sub.statusLabel':   'Status:',
        'tech.sub.amount':        'Amount: {amount} {currency}',
        'tech.sub.start':         'Start:',
        'tech.sub.expiry':        'Expiry:',
        'tech.sub.payment':       'Payment:',
        'tech.sub.currentStatus': 'Current Status:',
        'tech.sub.currentExpiry': 'Current Expiry:',
        'tech.sub.none':          'No subscription records found.',

        // ── Approve dialog ────────────────────────────────────────
        'tech.approve.title':           'Approve Technician',
        'tech.approve.confirmMsg':      'Are you sure you want to approve',
        'tech.approve.thisTechnician':  'this technician',
        'tech.approve.activateNote':    'Their account will be activated.',
        'tech.approve.processing':      'Approving...',
        'tech.approve.processingBtn':   'Processing...',
        'tech.approve.confirmBtn':      'Yes, Approve',
        'tech.approve.successMsg':      'Technician approved successfully!',
        'tech.approve.failedMsg':       'Approval failed.',
        'tech.approve.errorMsg':        'An error occurred during approval.',
        'tech.approve.snackbarSuccess': 'Technician approved successfully!',

        // ── List ──────────────────────────────────────────────────
        'tech.list.accessDenied':             'You do not have permission to view technicians.',
        'tech.list.title':                    'Technician Management',
        'tech.list.subtitle':                 'Manage technician profiles and verification',
        'tech.list.searchPlaceholder':        'Search technicians...',
        'tech.list.serviceFilterPlaceholder': 'Filter by service...',
        'tech.list.noFound':                  'No technicians found',
        'tech.list.stat.total':               'Total Technicians',
        'tech.list.stat.verified':            'Verified',
        'tech.list.stat.pending':             'Pending',
        'tech.list.stat.services':            'Services',
        'tech.list.col.technician':           'Technician',
        'tech.list.col.services':             'Services',
        'tech.list.col.location':             'Location',
        'tech.list.col.rating':               'Rating',
        'tech.list.col.status':               'Status',
        'tech.list.serviceCount':             '{n} service{s}',
        'tech.list.yearsExperience':          '{n} yrs experience',
        'tech.list.ratePerHour':              '{rate} TZS/hr',
        'tech.list.noRating':                 'No rating',
        'tech.list.tab.pending':              'New Registrations',
        'tech.list.tab.approved':             'Approved Technicians',
        'tech.list.retry':                    'Retry',
        'tech.list.pendingChanges':           '{n} pending change(s)',
    },

    sw: {
        // ── Common ────────────────────────────────────────────────
        'tech.common.refresh': 'Onyesha Upya',
        'tech.common.cancel':  'Ghairi',
        'tech.common.close':   'Funga',
        'tech.common.back':    'Rudi kwenye Orodha',
        'tech.common.na':      'Hakuna',
        'tech.common.unknown': 'Haijulikani',
        'tech.common.yes':     'Ndiyo',
        'tech.common.no':      'Hapana',

        // ── Verification statuses ─────────────────────────────────
        'tech.status.verified': 'Imethibitishwa',
        'tech.status.approved': 'Imeidhinishwa',
        'tech.status.pending':  'Inasubiri',
        'tech.status.rejected': 'Imekataliwa',

        // ── Registration ──────────────────────────────────────────
        'tech.reg.registered': 'Amejiandikisha',
        'tech.reg.incomplete': 'Haijakamilika',
        'tech.reg.step':       'Hatua {step}/6',

        // ── Access / Errors ───────────────────────────────────────
        'tech.accessDenied': 'Huna ruhusa kuona maelezo ya fundi.',
        'tech.notFound':     'Fundi hakupatikana.',
        'tech.loadFailed':   'Imeshindwa kupakia fundi.',
        'tech.invalidDate':  'Tarehe batili',

        // ── Header actions ────────────────────────────────────────
        'tech.action.approveTechnician': 'Idhinisha Fundi',

        // ── Pending banner ────────────────────────────────────────
        'tech.pending.banner': 'Fundi huyu ana maombi {n} ya mabadiliko yanayosubiri ukaguzi.',

        // ── Profile header ────────────────────────────────────────
        'tech.profile.jobsCount':  '(kazi {n})',
        'tech.profile.experience': 'Uzoefu:',
        'tech.profile.years':      'miaka {n}',
        'tech.profile.perHour':    '{rate} TZS/saa',

        // ── Sections ──────────────────────────────────────────────
        'tech.section.bio':                 'Wasifu',
        'tech.section.identification':      'Utambulisho',
        'tech.section.biometrics':          'Uthibitisho wa Bayometriki',
        'tech.section.services':            'Huduma',
        'tech.section.location':            'Eneo',
        'tech.section.portfolio':           'Portfolio ({n})',
        'tech.section.subscriptionHistory': 'Historia ya Usajili',
        'tech.section.account':             'Akaunti',
        'tech.section.payment':             'Akaunti ya Malipo',
        'tech.section.locationChanges':     'Maombi ya Kubadili Eneo',
        'tech.section.serviceChanges':      'Maombi ya Kubadili Huduma',

        // ── Bio ───────────────────────────────────────────────────
        'tech.bio.empty': 'Hakuna wasifu uliotolewa.',

        // ── Identification ────────────────────────────────────────
        'tech.id.nida':               'NIDA:',
        'tech.id.documentType':       'Aina ya Hati:',
        'tech.id.verificationStatus': 'Hali ya Uthibitisho:',
        'tech.id.documentLabel':      'Hati ya Kitambulisho:',
        'tech.id.noDocuments':        'Hakuna hati za kitambulisho zilizopakiwa bado.',

        // ── Biometrics ────────────────────────────────────────────
        'tech.bio.view':               'Onyesha',
        'tech.bio.hide':               'Ficha',
        'tech.bio.fingerprint':        'Alama ya Kidole',
        'tech.bio.face':               'Uso',
        'tech.bio.enrolled':           'Imesajiliwa',
        'tech.bio.notEnrolled':        'Haijasajiliwa',
        'tech.bio.faceCapture':        'Picha ya Uso',
        'tech.bio.fingerprintCapture': 'Data ya Alama ya Kidole',
        'tech.bio.capturedAt':         'Ilipigwa',
        'tech.bio.nextOfKin':          'Ndugu wa Karibu',
        'tech.bio.name':               'Jina:',
        'tech.bio.phone':              'Simu:',
        'tech.bio.relationship':       'Uhusiano:',
        'tech.bio.loadFailed':         'Imeshindwa kupakia data ya bayometriki.',
        'tech.bio.noBiometrics':       'Hakuna data ya bayometriki iliyochukuliwa.',
        'tech.bio.copy':               'Nakili',
        'tech.bio.copied':             'Imenakiliwa.',
        'tech.bio.copyFailed':         'Imeshindwa kunakili.',
        'tech.bio.thumb':              'Picha ya Kidole Gumba',
        'tech.bio.hand':               'Mkono:',
        'tech.bio.hand.left':          'Kushoto',
        'tech.bio.hand.right':         'Kulia',
        'tech.bio.liveness':           'Picha za Uhai',
        'tech.bio.action.left':        'Geuka kushoto',
        'tech.bio.action.right':       'Geuka kulia',
        'tech.bio.action.blink':       'Kupepesa macho',

        // ── Services ──────────────────────────────────────────────
        'tech.service.none': 'Hakuna huduma zilizopangiwa.',

        // ── Location ──────────────────────────────────────────────
        'tech.location.area':         'Eneo:',
        'tech.location.coordinates':  'Kuratibu:',
        'tech.location.lastUpdate':   'Sasisho la Mwisho la Eneo:',
        'tech.location.lastActivity': 'Shughuli ya Mwisho:',
        'tech.location.live':         'GPS ya Moja kwa Moja:',
        'tech.location.liveUpdated':  'GPS Ilisasishwa:',
        'tech.location.presence':     'Hali ya Mtandao:',
        'tech.location.online':       'Yupo mtandaoni',
        'tech.location.offline':      'Hayupo mtandaoni',

        // ── Account ───────────────────────────────────────────────
        'tech.account.status':        'Hali ya Akaunti:',
        'tech.account.active':        'Hai:',
        'tech.account.phoneVerified': 'Simu Imethibitishwa:',
        'tech.account.emailVerified': 'Barua Pepe Imethibitishwa:',
        'tech.account.language':      'Lugha:',
        'tech.account.joined':        'Alijiandikisha:',
        'tech.account.lastLogin':     'Kuingia kwa Mwisho:',
        'tech.account.lastDevice':    'Kifaa cha Mwisho:',
        'tech.account.lastIp':        'IP ya Mwisho:',
        'tech.account.locked':        'Imefungwa Hadi:',

        // ── Payout account ────────────────────────────────────────
        'tech.payment.none':          'Hakuna akaunti ya malipo iliyoongezwa.',
        'tech.payment.type':          'Aina:',
        'tech.payment.provider':      'Mtoa Huduma:',
        'tech.payment.accountName':   'Jina la Akaunti:',
        'tech.payment.accountNumber': 'Namba ya Akaunti:',
        'tech.payment.updated':       'Imesasishwa:',
        'tech.payment.masked':        'Namba imefichwa. Unahitaji ruhusa ya "kuona akaunti ya malipo" ili kuiona yote.',
        'tech.payment.type.bank':     'Akaunti ya benki',
        'tech.payment.type.lipa':     'Namba ya Lipa',
        'tech.payment.type.mobile':   'Pesa ya simu',

        // ── Change requests (service + location) ──────────────────
        'tech.change.none':            'Hakuna maombi.',
        'tech.change.reason':          'Sababu:',
        'tech.change.rejectionReason': 'Sababu ya kukataliwa:',
        'tech.change.requestedOn':     'Yaliombwa:',
        'tech.change.reviewedOn':      'Yalikaguliwa:',
        'tech.change.reviewedBy':      'Alikagua:',
        'tech.change.current':         'Sasa:',
        'tech.change.requested':       'Linaloombwa:',
        'tech.change.distance':        'Umbali:',
        'tech.change.km':              'km {n}',
        'tech.change.openMap':         'Fungua ramani',
        'tech.change.added':           'Ongeza:',
        'tech.change.removed':         'Ondoa:',
        'tech.change.blocked':         'Imezuiwa',
        'tech.change.blockedServices': 'Huduma zilizozuiwa:',
        'tech.change.approve':         'Idhinisha',
        'tech.change.reject':          'Kataa',
        'tech.change.unblock':         'Ruhusu Tena',
        'tech.change.title.approve':   'Idhinisha Ombi',
        'tech.change.title.reject':    'Kataa Ombi',
        'tech.change.title.unblock':   'Ruhusu Eneo Tena',
        'tech.change.msg.approve':     'Mabadiliko yaliyoombwa yatawekwa kwa fundi huyu.',
        'tech.change.msg.reject.service':  'Huduma zilizo kwenye ombi hili zitazuiwa kwa fundi huyu.',
        'tech.change.msg.reject.location': 'Eneo lililoombwa litazuiwa kwa fundi huyu.',
        'tech.change.msg.unblock':     'Eneo hili litaruhusiwa tena kwa fundi huyu.',
        'tech.change.reasonLabel':     'Sababu ya kukataa (angalau herufi 5)',
        'tech.change.reasonMin':       'Andika sababu yenye angalau herufi 5.',
        'tech.change.processing':      'Inachakata...',
        'tech.change.success.approve': 'Ombi limeidhinishwa.',
        'tech.change.success.reject':  'Ombi limekataliwa.',
        'tech.change.success.unblock': 'Eneo limeruhusiwa tena.',
        'tech.change.failed':          'Kitendo kimeshindikana. Jaribu tena.',

        // ── Subscription ──────────────────────────────────────────
        'tech.sub.plan':          'Mpango: {name}',
        'tech.sub.statusLabel':   'Hali:',
        'tech.sub.amount':        'Kiasi: {amount} {currency}',
        'tech.sub.start':         'Kuanza:',
        'tech.sub.expiry':        'Kuisha:',
        'tech.sub.payment':       'Malipo:',
        'tech.sub.currentStatus': 'Hali ya Sasa:',
        'tech.sub.currentExpiry': 'Kuisha kwa Sasa:',
        'tech.sub.none':          'Hakuna rekodi za usajili zilizopatikana.',

        // ── Approve dialog ────────────────────────────────────────
        'tech.approve.title':           'Idhinisha Fundi',
        'tech.approve.confirmMsg':      'Una uhakika unataka kumuidhinisha',
        'tech.approve.thisTechnician':  'fundi huyu',
        'tech.approve.activateNote':    'Akaunti yake itawashwa.',
        'tech.approve.processing':      'Inaidhinisha...',
        'tech.approve.processingBtn':   'Inachakata...',
        'tech.approve.confirmBtn':      'Ndiyo, Idhinisha',
        'tech.approve.successMsg':      'Fundi ameidhinishwa kwa mafanikio!',
        'tech.approve.failedMsg':       'Uidhinishaji umeshindikana.',
        'tech.approve.errorMsg':        'Hitilafu imetokea wakati wa uidhinishaji.',
        'tech.approve.snackbarSuccess': 'Fundi ameidhinishwa kwa mafanikio!',

        // ── List ──────────────────────────────────────────────────
        'tech.list.accessDenied':             'Huna ruhusa kuona mafundi.',
        'tech.list.title':                    'Usimamizi wa Mafundi',
        'tech.list.subtitle':                 'Simamia wasifu na uthibitisho wa mafundi',
        'tech.list.searchPlaceholder':        'Tafuta mafundi...',
        'tech.list.serviceFilterPlaceholder': 'Chuja kwa huduma...',
        'tech.list.noFound':                  'Hakuna mafundi walipatikana',
        'tech.list.stat.total':               'Jumla ya Mafundi',
        'tech.list.stat.verified':            'Imethibitishwa',
        'tech.list.stat.pending':             'Inasubiri',
        'tech.list.stat.services':            'Huduma',
        'tech.list.col.technician':           'Fundi',
        'tech.list.col.services':             'Huduma',
        'tech.list.col.location':             'Eneo',
        'tech.list.col.rating':               'Kiwango',
        'tech.list.col.status':               'Hali',
        'tech.list.serviceCount':             'huduma {n}',
        'tech.list.yearsExperience':          'uzoefu wa miaka {n}',
        'tech.list.ratePerHour':              '{rate} TZS/saa',
        'tech.list.noRating':                 'Hakuna kiwango',
        'tech.list.tab.pending':              'Usajili Mpya',
        'tech.list.tab.approved':             'Mafundi Walioidhinishwa',
        'tech.list.retry':                    'Jaribu Tena',
        'tech.list.pendingChanges':           'mabadiliko {n} yanasubiri',
    },
};

export function tTech(language, key, replacements) {
    let str =
        techniciansTranslations[language]?.[key] ||
        techniciansTranslations.en?.[key] ||
        key;

    if (replacements) {
        Object.entries(replacements).forEach(([k, v]) => {
            str = str.replace(new RegExp(`\\{${k}\\}`, 'g'), v);
        });
    }
    return str;
}