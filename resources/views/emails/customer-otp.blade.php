<!DOCTYPE html>
<html lang="{{ $lang }}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $t['title'] }}</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

                {{-- Header --}}
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">{{ $appName }}</div>
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">{{ $t['badge'] }}</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:26px;">
                        <h2 style="margin:0 0 8px;font-size:19px;font-weight:700;color:#0b3d5c;">{{ $t['title'] }}</h2>
                        <p style="margin:0 0 6px;font-size:15px;font-weight:700;color:#1d2b36;">{{ $t['greeting'] }}</p>
                        <p style="margin:0 0 20px;font-size:14px;line-height:1.6;color:#4b5563;">
                            {{ $t['intro'] }}
                        </p>

                        {{-- Code box --}}
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                               style="background:#f4f7f6;border-radius:12px;overflow:hidden;">
                            <tr>
                                <td align="center" style="padding:20px 18px;">
                                    <div style="font-size:11px;color:#6b7280;text-transform:uppercase;letter-spacing:.5px;font-weight:700;">
                                        {{ $t['code_label'] }}
                                    </div>
                                    <div style="font-size:34px;font-weight:800;letter-spacing:10px;margin-top:10px;color:#0b3d5c;font-family:'Courier New',Courier,monospace;">
                                        {{ $otp }}
                                    </div>
                                    <div style="font-size:13px;margin-top:12px;color:#b45309;font-weight:700;">
                                        ⏳ {{ $t['expires'] }}
                                    </div>
                                </td>
                            </tr>
                        </table>

                        @if (!empty($verifyUrl))
                            <table role="presentation" cellpadding="0" cellspacing="0" style="margin:22px auto 0;">
                                <tr>
                                    <td style="background:#0f766e;border-radius:10px;">
                                        <a href="{{ $verifyUrl }}"
                                           style="display:inline-block;padding:12px 26px;font-size:14px;font-weight:700;color:#ffffff;text-decoration:none;">
                                            {{ $t['button'] }}
                                        </a>
                                    </td>
                                </tr>
                            </table>
                        @endif

                        <p style="margin:22px 0 0;font-size:13px;line-height:1.6;color:#6b7280;">
                            🔒 {{ $t['security'] }}
                        </p>
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        {{ $t['footer'] }}
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>