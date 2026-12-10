<!DOCTYPE html>
<html lang="{{ $m['locale'] }}">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $m['title'] }}</title>
</head>
@php
    $accent  = ['submitted' => '#b45309', 'received' => '#0b3d5c', 'approved' => '#15803d', 'rejected' => '#b91c1c'][$m['type']] ?? '#0b3d5c';
    $badgeBg = ['submitted' => '#fffbeb', 'received' => '#eef4f8', 'approved' => '#f0fdf4', 'rejected' => '#fdecee'][$m['type']] ?? '#eef4f8';
@endphp
<body style="margin:0;padding:0;background:#f4f7f6;font-family:Arial,Helvetica,sans-serif;color:#1d2b36;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f7f6;padding:24px 12px;">
    <tr>
        <td align="center">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                   style="max-width:560px;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(11,61,92,.06);">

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
                        <div style="display:inline-block;background:{{ $badgeBg }};color:{{ $accent }};font-size:12px;font-weight:700;padding:4px 12px;border-radius:999px;margin-bottom:12px;">
                            {{ $m['badge'] ?? $m['type'] }}
                        </div>
                        <h2 style="margin:0 0 8px;font-size:19px;font-weight:700;color:{{ $accent }};">{{ $m['title'] }}</h2>

                        <p style="margin:0 0 8px;font-size:14px;line-height:1.6;color:#1d2b36;">{{ $m['greeting'] }}</p>
                        <p style="margin:0 0 18px;font-size:14px;line-height:1.6;color:#4b5563;">{{ $m['intro'] }}</p>

                        {{-- Detail rows --}}
                        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"
                               style="background:#f4f7f6;border-radius:12px;font-size:14px;overflow:hidden;margin-bottom:18px;">
                            @foreach ($m['rows'] as $label => $value)
                                <tr>
                                    <td style="padding:11px 16px;color:#6b7280;border-bottom:1px solid #e5e7eb;width:38%;">{{ $label }}</td>
                                    <td style="padding:11px 16px;font-weight:700;border-bottom:1px solid #e5e7eb;">{{ $value ?: '-' }}</td>
                                </tr>
                            @endforeach
                        </table>

                        {{-- To add --}}
                        <div style="margin:0 0 8px;font-size:13px;font-weight:700;color:#15803d;text-transform:uppercase;letter-spacing:.5px;">
                            + {{ $m['addedLabel'] }}
                        </div>
                        <div style="background:#f0fdf4;border-radius:12px;padding:12px 16px;margin-bottom:16px;">
                            @forelse ($m['added'] as $line)
                                <div style="font-size:14px;line-height:1.9;color:#1d2b36;">{{ $line }}</div>
                            @empty
                                <div style="font-size:14px;color:#6b7280;">{{ $m['none'] }}</div>
                            @endforelse
                        </div>

                        {{-- To remove --}}
                        <div style="margin:0 0 8px;font-size:13px;font-weight:700;color:#b91c1c;text-transform:uppercase;letter-spacing:.5px;">
                            − {{ $m['removedLabel'] }}
                        </div>
                        <div style="background:#fdecee;border-radius:12px;padding:12px 16px;margin-bottom:16px;">
                            @forelse ($m['removed'] as $line)
                                <div style="font-size:14px;line-height:1.9;color:#1d2b36;">{{ $line }}</div>
                            @empty
                                <div style="font-size:14px;color:#6b7280;">{{ $m['none'] }}</div>
                            @endforelse
                        </div>

                        {{-- Reason --}}
                        <div style="margin:18px 0 8px;font-size:13px;font-weight:700;color:#1d2b36;text-transform:uppercase;letter-spacing:.5px;">
                            {{ $m['reasonLabel'] }}
                        </div>
                        <div style="background:#f4f7f6;border-radius:12px;padding:12px 16px;font-size:14px;line-height:1.6;white-space:pre-line;color:#1d2b36;margin-bottom:16px;">
                            {{ $m['reason'] }}
                        </div>

                        @if ($m['type'] === 'rejected' && $m['rejectionReason'])
                            <div style="background:#fdecee;border:1px solid #fecaca;border-radius:12px;padding:14px 16px;margin-bottom:16px;">
                                <div style="color:#b91c1c;font-weight:700;font-size:13px;text-transform:uppercase;letter-spacing:.5px;margin-bottom:6px;">
                                    {{ $m['rejectionLabel'] }}
                                </div>
                                <div style="white-space:pre-line;font-size:14px;line-height:1.6;color:#991b1b;">{{ $m['rejectionReason'] }}</div>
                            </div>
                        @endif

                        @if ($m['buttonUrl'])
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
                        {{ $m['footer'] }}
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>