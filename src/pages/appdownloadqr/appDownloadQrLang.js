// src/pages/appdownloadqr/appDownloadQrLang.js
const TEXT = {
    en: {
        title: 'App Download QR', add: 'New QR code', search: 'Search label', all: 'All statuses',
        label: 'Label', ios: 'App Store link', android: 'Play Store link', valid: 'Valid for',
        keep: 'Keep current expiry', active: 'Active', expired: 'Expired', revoked: 'Revoked', total: 'Total',
        expires: 'Expires', status: 'Status', scans: 'Scans', clicks: 'iOS / Android clicks', actions: 'Actions',
        save: 'Save', cancel: 'Cancel', close: 'Close', copy: 'Copy link', download: 'Download', print: 'Print',
        empty: 'No QR codes yet.', denied: 'You do not have permission to view this page.',
        confirm: 'Delete this QR code? Printed copies will stop working.', ok: 'Done.', failed: 'Operation failed.',
        iosHint: 'Paste the App Store link. Leave empty to show "coming soon".',
        androidHint: 'Paste the Play Store link. Leave empty to show "coming soon".',
        scanMe: 'Scan to download OG Plus',
        day: '1 day', week: '1 week', month: '1 month', quarter: '3 months', half_year: '6 months',
        year: '1 year', never: 'Never expires',
    },
    sw: {
        title: 'QR za Kupakua App', add: 'QR mpya', search: 'Tafuta jina', all: 'Hali zote',
        label: 'Jina', ios: 'Link ya App Store', android: 'Link ya Play Store', valid: 'Inatumika kwa',
        keep: 'Acha muda wa sasa', active: 'Inafanya kazi', expired: 'Imeisha', revoked: 'Imezimwa', total: 'Jumla',
        expires: 'Inaisha', status: 'Hali', scans: 'Scan', clicks: 'Mibofyo iOS / Android', actions: 'Vitendo',
        save: 'Hifadhi', cancel: 'Ghairi', close: 'Funga', copy: 'Nakili link', download: 'Pakua', print: 'Chapisha',
        empty: 'Hakuna QR bado.', denied: 'Huna ruhusa ya kuona ukurasa huu.',
        confirm: 'Futa QR hii? Nakala zilizochapishwa zitaacha kufanya kazi.', ok: 'Imekamilika.', failed: 'Imeshindwa.',
        iosHint: 'Bandika link ya App Store. Acha wazi kuonyesha "inakuja".',
        androidHint: 'Bandika link ya Play Store. Acha wazi kuonyesha "inakuja".',
        scanMe: 'Scan kupakua OG Plus',
        day: 'Siku 1', week: 'Wiki 1', month: 'Mwezi 1', quarter: 'Miezi 3', half_year: 'Miezi 6',
        year: 'Mwaka 1', never: 'Haiishi',
    },
};

export const tAppQr = (language, key) => (TEXT[language] || TEXT.en)[key] || TEXT.en[key] || key;