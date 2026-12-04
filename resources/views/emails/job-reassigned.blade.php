<!DOCTYPE html>
<html lang="{{ $m['locale'] }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $m['title'] }}</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:520px;width:100%;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

                {{-- Header --}}
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">Nearby Fundi</div>
                        <div style="font-size:13px;opacity:.8;margin-top:3px;">{{ $m['section'] }}</div>
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:26px;">
                        <h2 style="margin:0 0 6px;font-size:19px;font-weight:700;color:#0b3d5c;">{{ $m['title'] }}</h2>
                        <p style="margin:0 0 6px;font-size:14px;line-height:1.6;color:#1d2b36;">{{ $m['greeting'] }}</p>
                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">{{ $m['intro'] }}</p>

                        {{-- Detail rows --}}
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                               style="background:#f4f7f6;border-radius:12px;font-size:14px;overflow:hidden;">
                            @foreach ($m['rows'] as $label => $value)
                                <tr>
                                    <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:42%;">{{ $label }}</td>
                                    <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $value ?: '-' }}</td>
                                </tr>
                            @endforeach
                        </table>

                        {{-- Notes --}}
                        @if ($m['notes'])
                            <div style="margin:18px 0 8px;font-size:13px;font-weight:700;color:#1d2b36;text-transform:uppercase;letter-spacing:.5px;">
                                {{ $m['notesLabel'] }}
                            </div>
                            <div style="background:#f4f7f6;border-radius:12px;padding:12px 16px;font-size:14px;line-height:1.6;white-space:pre-line;color:#1d2b36;">
                                {{ $m['notes'] }}
                            </div>
                        @endif

                        {{-- Attachments --}}
                        @if (!empty($m['attachments']))
                            <div style="margin:18px 0 8px;font-size:13px;font-weight:700;color:#1d2b36;text-transform:uppercase;letter-spacing:.5px;">
                                {{ $m['attachmentsLabel'] }}
                            </div>
                            <div style="background:#f4f7f6;border-radius:12px;padding:12px 16px;">
                                @foreach ($m['attachments'] as $name)
                                    <div style="font-size:14px;line-height:1.9;color:#1d2b36;">
                                        <span style="display:inline-block;width:6px;height:6px;background:#0f766e;border-radius:50%;margin-right:10px;vertical-align:middle;"></span>
                                        {{ $name }}
                                    </div>
                                @endforeach
                            </div>
                        @endif
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        {{ $m['footer'] }}
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>