@php
    $tones  = [
        'info'    => ['#0b3d5c', '#eef4f8'],
        'success' => ['#15803d', '#f0fdf4'],
        'danger'  => ['#b91c1c', '#fdecee'],
        'warning' => ['#b45309', '#fffbeb'],
    ];
    [$accent, $tint] = $tones[$m['tone'] ?? 'info'] ?? $tones['info'];
    $rows = $m['rows'] ?? [];
@endphp
<!DOCTYPE html>
<html lang="{{ $m['locale'] ?? 'en' }}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $m['title'] ?? 'Nearby Fundi' }}</title>
</head>
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:520px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

                {{-- Header --}}
                <tr>
                    <td style="background:#0b3d5c;padding:22px 26px;color:#ffffff;">
                        <div style="font-size:20px;font-weight:700;letter-spacing:.2px;">Nearby Fundi</div>
                        @if (!empty($m['section']))
                            <div style="font-size:13px;opacity:.8;margin-top:3px;">{{ $m['section'] }}</div>
                        @endif
                    </td>
                </tr>
                <tr><td style="height:4px;background:linear-gradient(90deg,#0f766e 0%,#10b981 100%);font-size:0;line-height:0;">&nbsp;</td></tr>

                {{-- Body --}}
                <tr>
                    <td style="padding:26px;">
                        <h2 style="margin:0 0 8px;font-size:19px;font-weight:700;color:{{ $accent }};">{{ $m['title'] ?? '' }}</h2>

                        @if (!empty($m['greeting']))
                            <p style="margin:0 0 8px;font-size:14px;line-height:1.6;color:#1d2b36;">{{ $m['greeting'] }}</p>
                        @endif

                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">{{ $m['intro'] ?? '' }}</p>

                        @if (!empty($m['code']))
                            <div style="background:{{ $tint }};border:1px dashed {{ $accent }};border-radius:12px;padding:20px;text-align:center;margin-bottom:18px;">
                                @if (!empty($m['codeLabel']))
                                    <div style="font-size:12px;color:#6b7280;text-transform:uppercase;letter-spacing:1.5px;margin-bottom:8px;">{{ $m['codeLabel'] }}</div>
                                @endif
                                <div style="font-size:32px;font-weight:700;letter-spacing:8px;color:{{ $accent }};font-family:'Courier New',monospace;">{{ $m['code'] }}</div>
                            </div>
                        @endif

                        @if (!empty($rows))
                            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                                   style="background:#f4f7f6;border-radius:12px;font-size:14px;overflow:hidden;margin-bottom:18px;">
                                @foreach ($rows as $label => $value)
                                    <tr>
                                        <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">{{ $label }}</td>
                                        <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $value }}</td>
                                    </tr>
                                @endforeach
                            </table>
                        @endif

                        @if (!empty($m['note']))
                            <p style="margin:0 0 6px;font-size:13px;line-height:1.6;color:#6b7280;">{{ $m['note'] }}</p>
                        @endif

                        @if (!empty($m['buttonUrl']) && !empty($m['buttonText']))
                            <p style="margin:22px 0 0;text-align:center;">
                                <a href="{{ $m['buttonUrl'] }}"
                                   style="display:inline-block;background:#0b3d5c;color:#ffffff;text-decoration:none;font-weight:700;font-size:14px;padding:12px 28px;border-radius:10px;">
                                    {{ $m['buttonText'] }}
                                </a>
                            </p>
                        @endif
                    </td>
                </tr>

                {{-- Footer --}}
                <tr>
                    <td style="padding:16px 26px;background:#f4f7f6;font-size:12px;color:#889;text-align:center;border-top:1px solid #e5e7eb;">
                        {{ $m['footer'] ?? 'This is an automatic message from Nearby Fundi.' }}
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>