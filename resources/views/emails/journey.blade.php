<!DOCTYPE html>
<html lang="{{ $m['locale'] }}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $m['title'] }}</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr><td align="center">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
               style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;">
            <tr>
                <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                    <div style="font-size:20px;font-weight:700;">Nearby Fundi</div>
                </td>
            </tr>
            <tr><td style="height:4px;background:#10b981;font-size:0;line-height:0;">&nbsp;</td></tr>
            <tr>
                <td style="padding:26px;">
                    <div style="display:inline-block;background:#f0fdf4;color:#15803d;font-size:12px;font-weight:700;padding:4px 12px;border-radius:999px;margin-bottom:12px;">
                        {{ $m['badge'] }}
                    </div>
                    <h2 style="margin:0 0 8px;font-size:19px;color:#15803d;">{{ $m['title'] }}</h2>
                    <p style="margin:0 0 8px;font-size:14px;line-height:1.6;">{{ $m['greeting'] }}</p>
                    <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">{{ $m['intro'] }}</p>

                    <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                           style="background:#f4f7f6;border-radius:12px;overflow:hidden;">
                        @foreach ($m['rows'] as $label => $value)
                            <tr>
                                <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">{{ $label }}</td>
                                <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $value }}</td>
                            </tr>
                        @endforeach
                    </table>
                </td>
            </tr>
            <tr>
                <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                    {{ $m['footer'] }}
                </td>
            </tr>
        </table>
    </td></tr>
</table>
</body>
</html>