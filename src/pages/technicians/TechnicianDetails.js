// src/pages/technicians/TechnicianDetails.js
import React, { useState, useEffect, useCallback } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import {
    Box, Paper, Typography, Avatar, Chip, CircularProgress, Alert,
    Card, CardContent, Grid, Divider, Button, Stack, Dialog, DialogTitle,
    DialogContent, DialogContentText, DialogActions, LinearProgress,
    IconButton, useMediaQuery, useTheme, alpha, TextField, Tooltip,
    Table as MuiTable, TableBody as MuiTableBody, TableCell as MuiTableCell,
    TableRow as MuiTableRow,
} from '@mui/material';
import {
    ArrowBack as ArrowBackIcon, Verified as VerifiedIcon,
    LocationOn as LocationIcon, Email as EmailIcon, Phone as PhoneIcon,
    Star as StarIcon, Image as ImageIcon, Close as CloseIcon,
    ZoomIn as ZoomInIcon, Person as PersonIcon, Work as WorkIcon,
    DocumentScanner as DocumentIcon, CalendarToday as CalendarIcon,
    Subscriptions as SubscriptionsIcon, CheckCircle as ApproveIcon,
    Refresh as RefreshIcon, Fingerprint as FingerprintIcon,
    Face as FaceIcon, Visibility as ViewIcon, VisibilityOff as HideIcon,
    ContentCopy as CopyIcon, Payments as PaymentsIcon,
    SwapHoriz as ChangeIcon, Map as MapIcon, Cancel as RejectIcon,
    LockOpen as UnblockIcon, ManageAccounts as AccountIcon,
    FiberManualRecord as DotIcon, MyLocation as LiveIcon,
} from '@mui/icons-material';
import { technicianService } from 'services/technician.service';
import { usePermissions } from 'hooks/usePermissions';
import { useLanguage } from 'context/LanguageContext';
import { showSnackbar } from 'utils/snackbar';
import { getImageUrl, isBase64Image, getBase64Mime } from 'utils/imageUtils';
import { tTech } from './technicianslang';
import appConfig from '../../config';

// ── Null-safe color palette ─────────────────────────────────
const colors = appConfig?.app?.colors || {};
const SEA = colors.sea || '#0f766e';
const SALAT = colors.salat || '#10b981';
const DARK = colors.dark || '#047857';

// ── Local helpers ───────────────────────────────────────────
/** Turn `key=value|key=value` into [[k, v], ...] (skips empty parts). */
const parseFingerprintMetadata = (str) => {
    if (!str || typeof str !== 'string') return [];
    return str
        .split('|')
        .map((part) => {
            const idx = part.indexOf('=');
            return idx === -1 ? [part.trim(), ''] : [part.slice(0, idx).trim(), part.slice(idx + 1).trim()];
        })
        .filter(([k]) => k.length > 0);
};

/** Extract `verified_at=...` from fingerprint data and format it safely. */
const extractVerifiedAt = (fingerprintData) => {
    if (!fingerprintData || typeof fingerprintData !== 'string') return null;
    const match = fingerprintData.match(/verified_at=([^|]+)/);
    if (!match) return null;
    const ts = (match[1] || '').trim();
    if (!ts) return null;
    try {
        const d = new Date(ts);
        if (Number.isNaN(d.getTime())) return ts;
        return d.toLocaleString();
    } catch {
        return ts;
    }
};

/** Safe date formatter — never throws. */
const safeFormatDate = (input, fallback = '-') => {
    if (!input) return fallback;
    try {
        const d = new Date(input);
        if (Number.isNaN(d.getTime())) return String(input);
        return d.toLocaleString();
    } catch {
        return String(input);
    }
};

/** Copy helper (with silent fallback for old browsers). */
const copyToClipboard = async (text) => {
    try {
        if (navigator?.clipboard?.writeText) {
            await navigator.clipboard.writeText(text);
            return true;
        }
    } catch { /* ignore */ }
    return false;
};

/** Raw base64 (jpeg) or an existing data URI → usable <img src>. */
const toDataUri = (b64) => {
    if (!b64 || typeof b64 !== 'string') return null;
    return b64.startsWith('data:') ? b64 : `data:image/jpeg;base64,${b64}`;
};

const STATUS_STYLE = {
    approved: { color: 'success.dark', bg: 'success.light', border: 'success.main' },
    pending:  { color: 'warning.dark', bg: 'warning.light', border: 'warning.main' },
    rejected: { color: 'error.dark',   bg: 'error.light',   border: 'error.main'   },
};

const chipColorFor = (status) =>
    status === 'active' ? 'success' :
        status === 'expired' ? 'error' :
            status === 'pending' ? 'warning' : 'default';

// ── Small layout pieces ─────────────────────────────────────
const SectionCard = ({ icon, title, action, children }) => (
    <Card variant="outlined" sx={{ borderColor: 'divider', bgcolor: 'background.paper' }}>
        <CardContent>
            <Stack direction="row" justifyContent="space-between" alignItems="center" mb={1.5} spacing={1}>
                <Typography variant="subtitle1" fontWeight={700} color="text.primary"
                            sx={{ display: 'flex', alignItems: 'center', gap: 1 }}>
                    {React.cloneElement(icon, { sx: { fontSize: 20, color: SEA } })}
                    {title}
                </Typography>
                {action}
            </Stack>
            {children}
        </CardContent>
    </Card>
);

const Row = ({ label, children }) => (
    <Typography variant="body2" component="div" sx={{ wordBreak: 'break-word' }}>
        <strong>{label}</strong> {children}
    </Typography>
);

const imgBoxSx = {
    mt: 0.5, maxWidth: 220, maxHeight: 220, borderRadius: 2,
    border: '1px solid', borderColor: 'divider', objectFit: 'cover',
    cursor: 'pointer', transition: 'transform 0.2s',
    '&:hover': { transform: 'scale(1.03)', borderColor: SEA },
};

// ── Component ───────────────────────────────────────────────
const TechnicianDetails = () => {
    const { id } = useParams();
    const navigate = useNavigate();
    const theme = useTheme();
    const isMobile = useMediaQuery(theme.breakpoints.down('sm'));

    const { language } = useLanguage();
    const t = (key, replacements) =>
        tTech(language, key, Object.fromEntries(
            Object.entries(replacements || {}).map(([k, v]) => [k, v ?? ''])
        ));

    // Overview payload: { technician, payment_account, location_changes, service_changes, blocked_services }
    const [overview, setOverview] = useState(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState(null);

    const { can } = usePermissions();
    const canView = can('technicians.view');
    const canApprove = can('technicians.approve');
    const canApproveService = can('service-changes.approve');
    const canRejectService = can('service-changes.reject');
    const canApproveLocation = can('location-changes.approve');
    const canRejectLocation = can('location-changes.reject');
    const canUnblockLocation = can('location-changes.unblock');

    // Image modal
    const [imageErrors, setImageErrors] = useState({});
    const [imageModalOpen, setImageModalOpen] = useState(false);
    const [imageModalSrc, setImageModalSrc] = useState('');
    const [imageModalAlt, setImageModalAlt] = useState('');

    // Approve technician dialog
    const [approveDialogOpen, setApproveDialogOpen] = useState(false);
    const [approveProcessing, setApproveProcessing] = useState(false);
    const [approveProgress, setApproveProgress] = useState(0);
    const [approveFeedback, setApproveFeedback] = useState(null);

    // Change-request review dialog: { kind: 'service'|'location', action: 'approve'|'reject'|'unblock', item, reason, processing, error }
    const [review, setReview] = useState(null);

    // Biometrics
    const [biometrics, setBiometrics] = useState(null);
    const [biometricsLoading, setBiometricsLoading] = useState(false);
    const [biometricsError, setBiometricsError] = useState(null);
    const [showBiometrics, setShowBiometrics] = useState(true);

    // ── Fetch overview ──────────────────────────────────────
    const fetchOverview = useCallback(async ({ silent = false } = {}) => {
        if (!id) return;
        if (!silent) setLoading(true);
        try {
            const response = await technicianService.getTechnicianOverview(id);
            if (response?.data?.status === 'success') {
                setOverview(response.data.data ?? null);
                setError(null);
            } else {
                setError(t('tech.notFound'));
            }
        } catch (err) {
            setError(err?.response?.data?.message || err?.message || t('tech.loadFailed'));
        } finally {
            setLoading(false);
        }
    }, [id, language]); // eslint-disable-line react-hooks/exhaustive-deps

    // ── Fetch biometrics ────────────────────────────────────
    const fetchBiometrics = useCallback(async () => {
        if (!id) return;
        setBiometricsLoading(true);
        setBiometricsError(null);
        try {
            const res = await technicianService.getTechnicianBiometrics(id);
            if (res?.data?.status === 'success') {
                setBiometrics(res.data.data ?? null);
            } else {
                setBiometricsError(t('tech.bio.loadFailed'));
            }
        } catch (err) {
            setBiometricsError(err?.message || t('tech.bio.loadFailed'));
        } finally {
            setBiometricsLoading(false);
        }
    }, [id, language]); // eslint-disable-line react-hooks/exhaustive-deps

    useEffect(() => {
        if (!canView) {
            setError(t('tech.accessDenied'));
            setLoading(false);
            return;
        }
        fetchOverview();
        fetchBiometrics();
    }, [id, canView, language, fetchOverview, fetchBiometrics]); // eslint-disable-line react-hooks/exhaustive-deps

    const toggleBiometrics = () => setShowBiometrics((v) => !v);

    // ── Image modal ─────────────────────────────────────────
    const handleImageError = (key) => setImageErrors((p) => ({ ...p, [key]: true }));

    const openImageModal = (src, alt = '') => {
        if (!src) return;
        setImageModalSrc(src);
        setImageModalAlt(alt);
        setImageModalOpen(true);
    };

    const closeImageModal = () => {
        setImageModalOpen(false);
        setImageModalSrc('');
        setImageModalAlt('');
    };

    // ── Status chips ────────────────────────────────────────
    const statusChip = (status, label) => {
        const s = STATUS_STYLE[status] || STATUS_STYLE.pending;
        return (
            <Chip
                label={label || t(`tech.status.${status}`)}
                size="small"
                sx={{
                    fontWeight: 700, bgcolor: s.bg, color: s.color,
                    border: '1.5px solid', borderColor: s.border, height: 26,
                }}
            />
        );
    };

    const getStatusChip = (technician) => {
        if (!technician) return null;
        const isVerified = technician.verified === true && technician.verification_status === 'approved';

        if (isVerified) {
            return (
                <Chip
                    label={t('tech.status.verified')}
                    icon={<VerifiedIcon sx={{ fontSize: 16 }} />}
                    sx={{
                        fontWeight: 700, bgcolor: 'success.light', color: 'success.dark',
                        border: '1.5px solid', borderColor: 'success.main', height: 32,
                        '& .MuiChip-icon': { color: 'success.dark' },
                    }}
                />
            );
        }

        const s = STATUS_STYLE[technician.verification_status] || STATUS_STYLE.pending;
        return (
            <Chip
                label={t(`tech.status.${STATUS_STYLE[technician.verification_status] ? technician.verification_status : 'pending'}`)}
                sx={{
                    fontWeight: 700, bgcolor: s.bg, color: s.color,
                    border: '1.5px solid', borderColor: s.border, height: 32,
                }}
            />
        );
    };

    // ── Approve technician ──────────────────────────────────
    const openApproveDialog = () => {
        setApproveDialogOpen(true);
        setApproveProgress(0);
        setApproveFeedback(null);
    };

    const closeApproveDialog = () => {
        if (!approveProcessing) {
            setApproveDialogOpen(false);
            setApproveProgress(0);
        }
    };

    const confirmApprove = async () => {
        setApproveProcessing(true);
        setApproveProgress(0);

        const interval = setInterval(() => {
            setApproveProgress((prev) => (prev < 90 ? Math.min(prev + Math.random() * 10, 90) : prev));
        }, 300);

        try {
            const response = await technicianService.approveTechnician(id);
            clearInterval(interval);
            setApproveProgress(100);

            if (response?.data?.status === 'success') {
                setApproveFeedback({ type: 'success', message: t('tech.approve.successMsg') });
                await fetchOverview({ silent: true });
                showSnackbar({ type: 'success', message: t('tech.approve.snackbarSuccess') });
            } else {
                setApproveFeedback({
                    type: 'error',
                    message: response?.data?.message || t('tech.approve.failedMsg'),
                });
            }
        } catch (err) {
            clearInterval(interval);
            setApproveProgress(0);
            setApproveFeedback({
                type: 'error',
                message: err?.response?.data?.message || err?.message || t('tech.approve.errorMsg'),
            });
        } finally {
            setApproveProcessing(false);
            setTimeout(() => {
                setApproveDialogOpen(false);
                setApproveProgress(0);
            }, 600);
        }
    };

    // ── Review change requests (approve / reject / unblock) ─
    const openReview = (kind, action, item) =>
        setReview({ kind, action, item, reason: '', processing: false, error: null });

    const closeReview = () => {
        if (!review?.processing) setReview(null);
    };

    const runReview = async () => {
        if (!review) return;
        const { kind, action, item, reason } = review;

        if (action === 'reject' && reason.trim().length < 5) {
            setReview((r) => ({ ...r, error: t('tech.change.reasonMin') }));
            return;
        }

        setReview((r) => ({ ...r, processing: true, error: null }));

        const calls = {
            service: {
                approve: () => technicianService.approveServiceChange(item.id),
                reject:  () => technicianService.rejectServiceChange(item.id, reason.trim()),
            },
            location: {
                approve: () => technicianService.approveLocationChange(item.id),
                reject:  () => technicianService.rejectLocationChange(item.id, reason.trim()),
                unblock: () => technicianService.unblockLocationChange(item.id),
            },
        };

        try {
            const res = await calls[kind][action]();
            if (res?.data?.status === 'success') {
                showSnackbar({ type: 'success', message: t(`tech.change.success.${action}`) });
                setReview(null);
                await fetchOverview({ silent: true });
            } else {
                setReview((r) => ({
                    ...r, processing: false,
                    error: res?.data?.message || t('tech.change.failed'),
                }));
            }
        } catch (err) {
            setReview((r) => ({
                ...r, processing: false,
                error: err?.response?.data?.message || err?.message || t('tech.change.failed'),
            }));
        }
    };

    // ── Copy helpers ────────────────────────────────────────
    const handleCopyFingerprint = async () => {
        const ok = await copyToClipboard(biometrics?.fingerprint_data || '');
        showSnackbar({
            type: ok ? 'success' : 'warning',
            message: ok ? t('tech.bio.copied') : t('tech.bio.copyFailed'),
        });
    };

    const handleCopyAccountNumber = async (value) => {
        const ok = await copyToClipboard(value || '');
        showSnackbar({
            type: ok ? 'success' : 'warning',
            message: ok ? t('tech.bio.copied') : t('tech.bio.copyFailed'),
        });
    };

    // ── Early states ────────────────────────────────────────
    if (loading) {
        return (
            <Box display="flex" justifyContent="center" alignItems="center" minHeight="400px">
                <CircularProgress size={40} thickness={4} sx={{ color: SEA }} />
            </Box>
        );
    }

    if (error) {
        return (
            <Box p={3}>
                <Alert severity="error" sx={{ borderRadius: 2, mb: 2 }}>{error}</Alert>
                <Button
                    variant="contained" startIcon={<ArrowBackIcon />}
                    onClick={() => navigate('/app/technicians')}
                    sx={{ borderRadius: 2, textTransform: 'none' }}
                >
                    {t('tech.common.back')}
                </Button>
            </Box>
        );
    }

    const technician = overview?.technician;
    if (!technician) return null;

    const payment = overview?.payment_account || null;
    const locationChanges = Array.isArray(overview?.location_changes) ? overview.location_changes : null;
    const serviceChanges = Array.isArray(overview?.service_changes) ? overview.service_changes : null;
    const blockedServices = Array.isArray(overview?.blocked_services) ? overview.blocked_services : [];

    const user = technician.user || {};
    const profilePhotoUrl = technician.profile_photo ? getImageUrl(technician.profile_photo) : null;
    const idDocumentUrl = technician.id_document_image ? getImageUrl(technician.id_document_image) : null;
    const hasIdDocument = Boolean(technician.id_document_type || technician.id_document_image);
    const isVerified = technician.verified === true && technician.verification_status === 'approved';

    // Defensive arrays
    const services = Array.isArray(technician.services) ? technician.services.filter(Boolean) : [];
    const portfolios = Array.isArray(technician.portfolios) ? technician.portfolios.filter(Boolean) : [];
    const subscriptions = Array.isArray(user.subscriptions) ? user.subscriptions.filter(Boolean) : [];

    const pendingCount =
        (locationChanges || []).filter((c) => c.status === 'pending').length +
        (serviceChanges || []).filter((c) => c.status === 'pending').length;

    // Biometric derivations
    const bio = biometrics || {};
    const fingerprintIsImage = isBase64Image(bio.fingerprint_data);
    const fingerprintIsMetadata = !!bio.fingerprint_data && !fingerprintIsImage;
    const parsedFingerprint = fingerprintIsMetadata ? parseFingerprintMetadata(bio.fingerprint_data) : [];
    const verifiedAtFromData = extractVerifiedAt(bio.fingerprint_data);
    const fingerprintCapturedAt = bio.fingerprint_captured_at || verifiedAtFromData || null;
    const thumbSrc = toDataUri(bio.thumb_image);
    const livenessFrames = Array.isArray(bio.liveness_frames) ? bio.liveness_frames : [];

    const faceIsImage = isBase64Image(bio.face_data);

    // Next of kin: biometrics endpoint first, overview technician as fallback
    const kin = {
        name:         bio.next_of_kin_name         || technician.next_of_kin_name,
        phone:        bio.next_of_kin_phone        || technician.next_of_kin_phone,
        relationship: bio.next_of_kin_relationship || technician.next_of_kin_relationship,
    };
    const hasNextOfKin = Boolean(kin.name || kin.phone || kin.relationship);

    const hasAnyBiometric = Boolean(
        bio.fingerprint_enrolled || bio.face_enrolled ||
        bio.fingerprint_data || bio.face_data || thumbSrc || livenessFrames.length
    );

    const hasLive = technician.live_latitude != null && technician.live_longitude != null;

    // ── Change request renderers ────────────────────────────
    const reviewedLine = (c) => c.reviewed_at && (
        <Typography variant="caption" color="text.secondary" display="block">
            {t('tech.change.reviewedOn')} {safeFormatDate(c.reviewed_at)}
            {c.reviewer?.name ? ` · ${t('tech.change.reviewedBy')} ${c.reviewer.name}` : ''}
        </Typography>
    );

    const renderLocationRequest = (c) => {
        const pending = c.status === 'pending';
        return (
            <Box key={`loc-${c.id}`} sx={{
                p: 2, bgcolor: 'action.hover', borderRadius: 2,
                border: '1px solid', borderColor: pending ? 'warning.main' : 'divider',
            }}>
                <Stack direction="row" justifyContent="space-between" alignItems="center" spacing={1} mb={1} flexWrap="wrap" useFlexGap>
                    {statusChip(c.status)}
                    {c.blocked && (
                        <Chip size="small" color="error" variant="outlined" label={t('tech.change.blocked')} />
                    )}
                </Stack>

                <Stack spacing={0.5}>
                    <Row label={t('tech.change.current')}>{c.old_area || t('tech.common.na')}</Row>
                    <Row label={t('tech.change.requested')}>{c.new_area || t('tech.common.na')}</Row>
                    {c.distance_km != null && (
                        <Row label={t('tech.change.distance')}>{t('tech.change.km', { n: c.distance_km })}</Row>
                    )}
                    <Row label={t('tech.change.reason')}>{c.reason || '-'}</Row>
                    {c.rejection_reason && (
                        <Row label={t('tech.change.rejectionReason')}>{c.rejection_reason}</Row>
                    )}
                    <Typography variant="caption" color="text.secondary">
                        {t('tech.change.requestedOn')} {safeFormatDate(c.created_at)}
                    </Typography>
                    {reviewedLine(c)}
                </Stack>

                <Stack direction="row" spacing={1} mt={1.5} flexWrap="wrap" useFlexGap>
                    {c.old_map_url && (
                        <Button size="small" variant="outlined" startIcon={<MapIcon />}
                                href={c.old_map_url} target="_blank" rel="noopener noreferrer"
                                sx={{ textTransform: 'none', borderRadius: 2 }}>
                            {t('tech.change.current')} · {t('tech.change.openMap')}
                        </Button>
                    )}
                    {c.new_map_url && (
                        <Button size="small" variant="outlined" startIcon={<MapIcon />}
                                href={c.new_map_url} target="_blank" rel="noopener noreferrer"
                                sx={{ textTransform: 'none', borderRadius: 2 }}>
                            {t('tech.change.requested')} · {t('tech.change.openMap')}
                        </Button>
                    )}
                </Stack>

                {(pending && (canApproveLocation || canRejectLocation)) || (c.blocked && canUnblockLocation) ? (
                    <Stack direction="row" spacing={1} mt={1.5} flexWrap="wrap" useFlexGap>
                        {pending && canApproveLocation && (
                            <Button size="small" variant="contained" startIcon={<ApproveIcon />}
                                    onClick={() => openReview('location', 'approve', c)}
                                    sx={{ textTransform: 'none', borderRadius: 2, bgcolor: SALAT, '&:hover': { bgcolor: DARK } }}>
                                {t('tech.change.approve')}
                            </Button>
                        )}
                        {pending && canRejectLocation && (
                            <Button size="small" variant="outlined" color="error" startIcon={<RejectIcon />}
                                    onClick={() => openReview('location', 'reject', c)}
                                    sx={{ textTransform: 'none', borderRadius: 2 }}>
                                {t('tech.change.reject')}
                            </Button>
                        )}
                        {c.blocked && canUnblockLocation && (
                            <Button size="small" variant="outlined" startIcon={<UnblockIcon />}
                                    onClick={() => openReview('location', 'unblock', c)}
                                    sx={{ textTransform: 'none', borderRadius: 2 }}>
                                {t('tech.change.unblock')}
                            </Button>
                        )}
                    </Stack>
                ) : null}
            </Box>
        );
    };

    const renderServiceList = (label, list, color) => (
        list && list.length > 0 && (
            <Box>
                <Typography variant="body2" fontWeight={700} mb={0.5}>{label}</Typography>
                <Stack direction="row" spacing={0.5} flexWrap="wrap" useFlexGap>
                    {list.map((s) => (
                        <Chip key={s.id} size="small" color={color} variant="outlined"
                              label={language === 'sw' && s.name_sw ? s.name_sw : (s.name || `#${s.id}`)} />
                    ))}
                </Stack>
            </Box>
        )
    );

    const renderServiceRequest = (c) => {
        const pending = c.status === 'pending';
        return (
            <Box key={`svc-${c.id}`} sx={{
                p: 2, bgcolor: 'action.hover', borderRadius: 2,
                border: '1px solid', borderColor: pending ? 'warning.main' : 'divider',
            }}>
                <Box mb={1}>{statusChip(c.status)}</Box>

                <Stack spacing={1}>
                    {renderServiceList(t('tech.change.added'), c.added_services, 'success')}
                    {renderServiceList(t('tech.change.removed'), c.removed_services, 'error')}
                    <Row label={t('tech.change.reason')}>{c.reason || '-'}</Row>
                    {c.rejection_reason && (
                        <Row label={t('tech.change.rejectionReason')}>{c.rejection_reason}</Row>
                    )}
                    <Typography variant="caption" color="text.secondary">
                        {t('tech.change.requestedOn')} {safeFormatDate(c.created_at)}
                    </Typography>
                    {reviewedLine(c)}
                </Stack>

                {pending && (canApproveService || canRejectService) && (
                    <Stack direction="row" spacing={1} mt={1.5} flexWrap="wrap" useFlexGap>
                        {canApproveService && (
                            <Button size="small" variant="contained" startIcon={<ApproveIcon />}
                                    onClick={() => openReview('service', 'approve', c)}
                                    sx={{ textTransform: 'none', borderRadius: 2, bgcolor: SALAT, '&:hover': { bgcolor: DARK } }}>
                                {t('tech.change.approve')}
                            </Button>
                        )}
                        {canRejectService && (
                            <Button size="small" variant="outlined" color="error" startIcon={<RejectIcon />}
                                    onClick={() => openReview('service', 'reject', c)}
                                    sx={{ textTransform: 'none', borderRadius: 2 }}>
                                {t('tech.change.reject')}
                            </Button>
                        )}
                    </Stack>
                )}
            </Box>
        );
    };

    return (
        <Box sx={{ p: { xs: 1.5, sm: 2.5 }, m: 0, bgcolor: 'background.default', minHeight: '100vh' }}>
            <Paper elevation={0} sx={{
                width: '100%', borderRadius: 3, overflow: 'hidden',
                border: '1px solid', borderColor: 'divider', bgcolor: 'background.paper',
            }}>
                {/* ═══ HEADER ═══ */}
                <Box sx={{
                    px: { xs: 2, sm: 3 }, py: 2.5,
                    borderBottom: '1px solid', borderColor: 'divider',
                    display: 'flex', justifyContent: 'space-between',
                    alignItems: 'center', flexWrap: 'wrap', gap: 2,
                }}>
                    <Button
                        startIcon={<ArrowBackIcon />}
                        onClick={() => navigate('/app/technicians')}
                        sx={{
                            color: SEA, fontWeight: 600, textTransform: 'none',
                            '&:hover': { bgcolor: alpha(SEA, 0.08) },
                        }}
                    >
                        {t('tech.common.back')}
                    </Button>

                    <Stack direction="row" spacing={1.5}>
                        <Button
                            variant="outlined" startIcon={<RefreshIcon />}
                            onClick={() => { fetchOverview(); fetchBiometrics(); }}
                            disabled={loading || biometricsLoading}
                            size={isMobile ? 'small' : 'medium'}
                            sx={{
                                borderRadius: 2, textTransform: 'none', fontWeight: 600,
                                borderColor: 'divider',
                                '&:hover': { borderColor: SEA },
                            }}
                        >
                            {t('tech.common.refresh')}
                        </Button>
                        {canApprove && !isVerified && (
                            <Button
                                variant="contained" startIcon={<ApproveIcon />}
                                onClick={openApproveDialog}
                                sx={{
                                    borderRadius: 2, textTransform: 'none', fontWeight: 700,
                                    bgcolor: SALAT,
                                    '&:hover': { bgcolor: DARK },
                                }}
                            >
                                {t('tech.action.approveTechnician')}
                            </Button>
                        )}
                    </Stack>
                </Box>

                {approveFeedback && (
                    <Box sx={{ px: { xs: 2, sm: 3 }, pt: 2 }}>
                        <Alert
                            severity={approveFeedback.type}
                            onClose={() => setApproveFeedback(null)}
                            sx={{ borderRadius: 2 }}
                        >
                            {approveFeedback.message}
                        </Alert>
                    </Box>
                )}

                {pendingCount > 0 && (
                    <Box sx={{ px: { xs: 2, sm: 3 }, pt: 2 }}>
                        <Alert severity="info" icon={<ChangeIcon />} sx={{ borderRadius: 2 }}>
                            {t('tech.pending.banner', { n: pendingCount })}
                        </Alert>
                    </Box>
                )}

                {/* ═══ PROFILE HEADER ═══ */}
                <Box sx={{
                    px: { xs: 2, sm: 3, md: 4 }, py: { xs: 2, sm: 3, md: 4 },
                    display: 'flex', flexDirection: { xs: 'column', md: 'row' }, gap: 3,
                    alignItems: { xs: 'center', md: 'flex-start' },
                    borderBottom: '1px solid', borderColor: 'divider',
                    bgcolor: 'action.hover', mt: 2,
                }}>
                    <Box
                        sx={{
                            position: 'relative',
                            cursor: profilePhotoUrl ? 'pointer' : 'default',
                            flexShrink: 0,
                        }}
                        onClick={() => profilePhotoUrl && openImageModal(profilePhotoUrl, `${user.name || 'Technician'} Profile`)}
                    >
                        <Avatar
                            src={profilePhotoUrl || undefined}
                            sx={{
                                width: { xs: 120, sm: 140, md: 160 },
                                height: { xs: 120, sm: 140, md: 160 },
                                bgcolor: SEA, fontSize: '4rem', fontWeight: 700,
                                border: `4px solid ${alpha(SEA, 0.15)}`,
                                boxShadow: '0 4px 20px rgba(0,0,0,0.06)',
                                transition: 'all 0.2s',
                                '&:hover': profilePhotoUrl ? {
                                    transform: 'scale(1.03)',
                                    borderColor: SEA,
                                } : undefined,
                            }}
                            onError={() => handleImageError('profile')}
                        >
                            {!profilePhotoUrl || imageErrors['profile']
                                ? (user.name?.charAt(0) || 'T').toUpperCase()
                                : null}
                        </Avatar>
                        {profilePhotoUrl && !imageErrors['profile'] && (
                            <Box sx={{
                                position: 'absolute', bottom: 4, right: 4,
                                backgroundColor: 'rgba(0,0,0,0.6)', borderRadius: '50%',
                                p: 0.5, display: 'flex', alignItems: 'center', justifyContent: 'center',
                            }}>
                                <ZoomInIcon sx={{ fontSize: 18, color: '#fff' }} />
                            </Box>
                        )}
                    </Box>

                    <Box flex={1} textAlign={{ xs: 'center', md: 'left' }}>
                        <Stack direction={{ xs: 'column', sm: 'row' }} spacing={1.5}
                               alignItems={{ xs: 'center', sm: 'flex-start' }} mb={1}>
                            <Typography variant="h4" fontWeight={700} color="text.primary">
                                {user.name || t('tech.common.unknown')}
                            </Typography>
                            {getStatusChip(technician)}
                        </Stack>

                        <Stack direction="row" spacing={1} flexWrap="wrap" useFlexGap
                               sx={{ mb: 1.5, justifyContent: { xs: 'center', md: 'flex-start' } }}>
                            <Chip
                                label={technician.registration_completed ? t('tech.reg.registered') : t('tech.reg.incomplete')}
                                size="small"
                                sx={{
                                    fontWeight: 600,
                                    bgcolor: technician.registration_completed ? 'success.light' : 'action.hover',
                                    color: technician.registration_completed ? 'success.dark' : 'text.secondary',
                                    border: '1px solid',
                                    borderColor: technician.registration_completed ? 'success.main' : 'divider',
                                }}
                            />
                            <Chip
                                label={t('tech.reg.step', { step: technician.registration_step || 0 })}
                                size="small"
                                sx={{ fontWeight: 600, bgcolor: 'action.hover' }}
                            />
                            <Chip
                                size="small"
                                icon={<DotIcon sx={{ fontSize: 12 }} />}
                                label={technician.is_online ? t('tech.location.online') : t('tech.location.offline')}
                                sx={{
                                    fontWeight: 600, bgcolor: 'action.hover',
                                    '& .MuiChip-icon': { color: technician.is_online ? 'success.main' : 'text.disabled' },
                                }}
                            />
                        </Stack>

                        <Stack direction={{ xs: 'column', sm: 'row' }} spacing={1.5} flexWrap="wrap" useFlexGap
                               alignItems={{ xs: 'center', sm: 'flex-start' }}>
                            <Box display="flex" alignItems="center" gap={1}>
                                <EmailIcon sx={{ fontSize: 18, color: 'text.secondary' }} />
                                <Typography variant="body2">{user.email || t('tech.common.na')}</Typography>
                            </Box>
                            <Box display="flex" alignItems="center" gap={1}>
                                <PhoneIcon sx={{ fontSize: 18, color: 'text.secondary' }} />
                                <Typography variant="body2">{user.phone || t('tech.common.na')}</Typography>
                            </Box>
                            <Box display="flex" alignItems="center" gap={1}>
                                <LocationIcon sx={{ fontSize: 18, color: 'text.secondary' }} />
                                <Typography variant="body2">{technician.area || t('tech.common.na')}</Typography>
                            </Box>
                        </Stack>

                        <Stack direction="row" spacing={2.5} flexWrap="wrap" useFlexGap
                               sx={{ mt: 1.5, justifyContent: { xs: 'center', md: 'flex-start' } }}>
                            <Box display="flex" alignItems="center" gap={0.5}>
                                <StarIcon sx={{ fontSize: 20, color: 'warning.main' }} />
                                <Typography variant="body2" fontWeight={700}>
                                    {technician.rating != null ? Number(technician.rating).toFixed(1) : t('tech.common.na')}
                                </Typography>
                                <Typography variant="caption" color="text.secondary">
                                    {t('tech.profile.jobsCount', { n: technician.completed_jobs_count ?? 0 })}
                                </Typography>
                            </Box>
                            {technician.experience != null && (
                                <Typography variant="body2">
                                    <strong>{t('tech.profile.experience')}</strong>{' '}
                                    {t('tech.profile.years', { n: technician.experience })}
                                </Typography>
                            )}
                            {technician.hourly_rate != null && (
                                <Typography variant="body2" fontWeight={700} color={SEA}>
                                    {t('tech.profile.perHour', { rate: technician.hourly_rate })}
                                </Typography>
                            )}
                        </Stack>
                    </Box>
                </Box>

                {/* ═══ DETAILS CONTENT ═══ */}
                <Box sx={{ p: { xs: 2, sm: 3, md: 4 } }}>
                    <Grid container spacing={3}>
                        {/* LEFT COLUMN */}
                        <Grid item xs={12} md={6}>
                            <Stack spacing={3}>
                                {/* Bio */}
                                <SectionCard icon={<PersonIcon />} title={t('tech.section.bio')}>
                                    <Typography variant="body2" color="text.secondary" sx={{ lineHeight: 1.8 }}>
                                        {technician.bio || t('tech.bio.empty')}
                                    </Typography>
                                </SectionCard>

                                {/* Identification */}
                                <SectionCard icon={<DocumentIcon />} title={t('tech.section.identification')}>
                                    {hasIdDocument ? (
                                        <Stack spacing={1.5}>
                                            {technician.nida && (
                                                <Row label={t('tech.id.nida')}>{technician.nida}</Row>
                                            )}
                                            <Row label={t('tech.id.documentType')}>
                                                {technician.id_document_type || t('tech.common.na')}
                                            </Row>
                                            <Row label={t('tech.id.verificationStatus')}>
                                                {technician.verification_status || t('tech.common.na')}
                                            </Row>
                                            {idDocumentUrl && !imageErrors['id'] && (
                                                <Box mt={1}>
                                                    <Typography variant="body2" fontWeight={600} mb={1}>
                                                        {t('tech.id.documentLabel')}
                                                    </Typography>
                                                    <Box
                                                        component="img"
                                                        src={idDocumentUrl}
                                                        alt="ID Document"
                                                        onClick={() => openImageModal(idDocumentUrl, 'ID Document')}
                                                        sx={{
                                                            maxWidth: '100%', maxHeight: 250,
                                                            border: '1px solid', borderColor: 'divider',
                                                            borderRadius: 2, objectFit: 'contain',
                                                            bgcolor: 'action.hover', p: 1, cursor: 'pointer',
                                                            transition: 'all 0.2s',
                                                            '&:hover': { borderColor: SEA, transform: 'scale(1.02)' },
                                                        }}
                                                        onError={() => handleImageError('id')}
                                                    />
                                                </Box>
                                            )}
                                        </Stack>
                                    ) : (
                                        <Typography variant="body2" color="text.secondary">
                                            {t('tech.id.noDocuments')}
                                        </Typography>
                                    )}
                                </SectionCard>

                                {/* ═══ Biometric Verification ═══ */}
                                <SectionCard
                                    icon={<FingerprintIcon />}
                                    title={t('tech.section.biometrics')}
                                    action={(
                                        <Stack direction="row" spacing={1}>
                                            <IconButton
                                                size="small"
                                                onClick={fetchBiometrics}
                                                disabled={biometricsLoading}
                                                title={t('tech.common.refresh')}
                                            >
                                                <RefreshIcon fontSize="small" />
                                            </IconButton>
                                            <Button
                                                size="small"
                                                variant="outlined"
                                                startIcon={showBiometrics ? <HideIcon /> : <ViewIcon />}
                                                onClick={toggleBiometrics}
                                                sx={{ borderRadius: 2, textTransform: 'none', fontWeight: 600 }}
                                            >
                                                {showBiometrics ? t('tech.bio.hide') : t('tech.bio.view')}
                                            </Button>
                                        </Stack>
                                    )}
                                >
                                    {biometricsLoading && !biometrics && (
                                        <Box display="flex" justifyContent="center" py={3}>
                                            <CircularProgress size={28} />
                                        </Box>
                                    )}

                                    {biometricsError && !biometrics && (
                                        <Alert severity="error" sx={{ borderRadius: 2, mb: 2 }}>
                                            {biometricsError}
                                        </Alert>
                                    )}

                                    {biometrics && !hasAnyBiometric && (
                                        <Typography variant="body2" color="text.secondary">
                                            {t('tech.bio.noBiometrics')}
                                        </Typography>
                                    )}

                                    {showBiometrics && biometrics && hasAnyBiometric && (
                                        <Stack spacing={2}>
                                            {/* Enrollment summary */}
                                            <Grid container spacing={1.5}>
                                                <Grid item xs={6}>
                                                    <Box sx={{ p: 1.5, borderRadius: 2, bgcolor: 'action.hover' }}>
                                                        <Stack direction="row" spacing={1} alignItems="center">
                                                            <FingerprintIcon fontSize="small" color="primary" />
                                                            <Typography variant="caption" fontWeight={700}>
                                                                {t('tech.bio.fingerprint')}
                                                            </Typography>
                                                        </Stack>
                                                        <Typography variant="body2" fontWeight={600} mt={0.5}>
                                                            {bio.fingerprint_enrolled ? t('tech.bio.enrolled') : t('tech.bio.notEnrolled')}
                                                        </Typography>
                                                    </Box>
                                                </Grid>
                                                <Grid item xs={6}>
                                                    <Box sx={{ p: 1.5, borderRadius: 2, bgcolor: 'action.hover' }}>
                                                        <Stack direction="row" spacing={1} alignItems="center">
                                                            <FaceIcon fontSize="small" color="primary" />
                                                            <Typography variant="caption" fontWeight={700}>
                                                                {t('tech.bio.face')}
                                                            </Typography>
                                                        </Stack>
                                                        <Typography variant="body2" fontWeight={600} mt={0.5}>
                                                            {bio.face_enrolled ? t('tech.bio.enrolled') : t('tech.bio.notEnrolled')}
                                                        </Typography>
                                                    </Box>
                                                </Grid>
                                            </Grid>

                                            {/* ══ FINGERPRINT DATA (metadata) ══ */}
                                            {fingerprintIsMetadata && (
                                                <Box>
                                                    <Stack direction="row" alignItems="center" justifyContent="space-between" mb={0.5}>
                                                        <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                            {t('tech.bio.fingerprintCapture')}
                                                        </Typography>
                                                        <Tooltip title={t('tech.bio.copy')}>
                                                            <IconButton size="small" onClick={handleCopyFingerprint}>
                                                                <CopyIcon fontSize="small" />
                                                            </IconButton>
                                                        </Tooltip>
                                                    </Stack>

                                                    {parsedFingerprint.length > 0 ? (
                                                        <MuiTable size="small" sx={{
                                                            border: '1px solid', borderColor: 'divider',
                                                            borderRadius: 2, overflow: 'hidden',
                                                        }}>
                                                            <MuiTableBody>
                                                                {parsedFingerprint.map(([k, v]) => (
                                                                    <MuiTableRow key={`${k}-${v}`}>
                                                                        <MuiTableCell sx={{
                                                                            fontWeight: 700, py: 0.75, width: 140,
                                                                            borderColor: 'divider', textTransform: 'capitalize',
                                                                        }}>
                                                                            {k.replace(/_/g, ' ')}
                                                                        </MuiTableCell>
                                                                        <MuiTableCell sx={{
                                                                            py: 0.75, borderColor: 'divider',
                                                                            wordBreak: 'break-all', fontFamily: 'monospace', fontSize: '0.8rem',
                                                                        }}>
                                                                            {v || '-'}
                                                                        </MuiTableCell>
                                                                    </MuiTableRow>
                                                                ))}
                                                            </MuiTableBody>
                                                        </MuiTable>
                                                    ) : (
                                                        <Box sx={{
                                                            p: 1.5, border: '1px solid', borderColor: 'divider',
                                                            borderRadius: 2, bgcolor: 'action.hover',
                                                            fontFamily: 'monospace', fontSize: '0.8rem',
                                                            wordBreak: 'break-all',
                                                        }}>
                                                            {bio.fingerprint_data}
                                                        </Box>
                                                    )}

                                                    {fingerprintCapturedAt && (
                                                        <Typography variant="caption" display="block" mt={1} color="text.secondary">
                                                            <strong>{t('tech.bio.capturedAt')}:</strong> {safeFormatDate(fingerprintCapturedAt)}
                                                        </Typography>
                                                    )}
                                                </Box>
                                            )}

                                            {/* Fingerprint as image (legacy) */}
                                            {fingerprintIsImage && (
                                                <Box>
                                                    <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                        {t('tech.bio.fingerprintCapture')}
                                                    </Typography>
                                                    <Box
                                                        component="img"
                                                        src={`data:${getBase64Mime(bio.fingerprint_data)};base64,${bio.fingerprint_data}`}
                                                        alt="Fingerprint capture"
                                                        onClick={() => openImageModal(
                                                            `data:${getBase64Mime(bio.fingerprint_data)};base64,${bio.fingerprint_data}`,
                                                            'Fingerprint Capture'
                                                        )}
                                                        sx={imgBoxSx}
                                                    />
                                                </Box>
                                            )}

                                            {/* ══ THUMB PHOTO (new registration flow) ══ */}
                                            {thumbSrc && (
                                                <Box>
                                                    <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                        {t('tech.bio.thumb')}
                                                        {bio.fingerprint_hand
                                                            ? ` · ${t('tech.bio.hand')} ${t(`tech.bio.hand.${bio.fingerprint_hand}`)}`
                                                            : ''}
                                                    </Typography>
                                                    <Box
                                                        component="img"
                                                        src={thumbSrc}
                                                        alt="Thumb photo"
                                                        onClick={() => openImageModal(thumbSrc, t('tech.bio.thumb'))}
                                                        sx={imgBoxSx}
                                                    />
                                                </Box>
                                            )}

                                            {/* ══ FACE CAPTURE ══ */}
                                            {faceIsImage && (
                                                <Box>
                                                    <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                        {t('tech.bio.faceCapture')}
                                                    </Typography>
                                                    <Box
                                                        component="img"
                                                        src={`data:${getBase64Mime(bio.face_data)};base64,${bio.face_data}`}
                                                        alt="Face capture"
                                                        onClick={() => openImageModal(
                                                            `data:${getBase64Mime(bio.face_data)};base64,${bio.face_data}`,
                                                            'Face Capture'
                                                        )}
                                                        sx={imgBoxSx}
                                                    />
                                                </Box>
                                            )}

                                            {/* ══ LIVENESS FRAMES (one per action) ══ */}
                                            {livenessFrames.length > 0 && (
                                                <Box>
                                                    <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                        {t('tech.bio.liveness')}
                                                    </Typography>
                                                    <Stack direction="row" spacing={1.5} flexWrap="wrap" useFlexGap mt={0.5}>
                                                        {livenessFrames.map((f, i) => {
                                                            const src = toDataUri(f?.image);
                                                            if (!src) return null;
                                                            const label = t(`tech.bio.action.${f.action}`);
                                                            return (
                                                                <Box key={`${f.action}-${i}`} sx={{ textAlign: 'center' }}>
                                                                    <Box
                                                                        component="img"
                                                                        src={src}
                                                                        alt={label}
                                                                        onClick={() => openImageModal(src, label)}
                                                                        sx={{ ...imgBoxSx, mt: 0, width: 100, height: 100 }}
                                                                    />
                                                                    <Typography variant="caption" display="block" color="text.secondary">
                                                                        {label}
                                                                    </Typography>
                                                                </Box>
                                                            );
                                                        })}
                                                    </Stack>
                                                </Box>
                                            )}

                                            {bio.face_captured_at && (
                                                <Typography variant="caption" color="text.secondary">
                                                    <strong>{t('tech.bio.face')} {t('tech.bio.capturedAt')}:</strong>{' '}
                                                    {safeFormatDate(bio.face_captured_at)}
                                                </Typography>
                                            )}
                                        </Stack>
                                    )}

                                    {/* Next of kin (shown even if biometrics are hidden) */}
                                    {hasNextOfKin && (
                                        <Box mt={2}>
                                            <Typography variant="caption" fontWeight={700} color="text.secondary">
                                                {t('tech.bio.nextOfKin')}
                                            </Typography>
                                            <Box sx={{ mt: 0.5, p: 1.5, borderRadius: 2, bgcolor: 'action.hover' }}>
                                                <Row label={t('tech.bio.name')}>{kin.name || '-'}</Row>
                                                <Row label={t('tech.bio.phone')}>{kin.phone || '-'}</Row>
                                                <Row label={t('tech.bio.relationship')}>{kin.relationship || '-'}</Row>
                                            </Box>
                                        </Box>
                                    )}
                                </SectionCard>

                                {/* Services */}
                                <SectionCard icon={<WorkIcon />} title={t('tech.section.services')}>
                                    {services.length > 0 ? (
                                        <Grid container spacing={1.5}>
                                            {services.map((service, idx) => (
                                                <Grid item xs={12} sm={6} key={service.id ?? `svc-${idx}`}>
                                                    <Box sx={{
                                                        p: 2, bgcolor: 'action.hover', borderRadius: 2,
                                                        border: '1px solid', borderColor: 'divider',
                                                        transition: 'all 0.2s',
                                                        '&:hover': { borderColor: SEA, bgcolor: alpha(SEA, 0.04) },
                                                    }}>
                                                        <Typography variant="body2" fontWeight={600} color="text.primary">
                                                            {service.name || t('tech.common.unknown')}
                                                        </Typography>
                                                        {service.swahili_name && (
                                                            <Typography variant="caption" color="text.secondary" display="block">
                                                                {service.swahili_name}
                                                            </Typography>
                                                        )}
                                                        {Array.isArray(service.categories) && service.categories.length > 0 && (
                                                            <Stack direction="row" spacing={0.5} flexWrap="wrap" useFlexGap mt={0.75}>
                                                                {service.categories.map((c) => (
                                                                    <Chip key={c.service_categoryID ?? c.id ?? c.category_name}
                                                                          size="small" variant="outlined"
                                                                          label={language === 'sw' && c.swahili_name ? c.swahili_name : c.category_name} />
                                                                ))}
                                                            </Stack>
                                                        )}
                                                    </Box>
                                                </Grid>
                                            ))}
                                        </Grid>
                                    ) : (
                                        <Typography variant="body2" color="text.secondary">
                                            {t('tech.service.none')}
                                        </Typography>
                                    )}
                                </SectionCard>

                                {/* Location */}
                                <SectionCard icon={<LocationIcon />} title={t('tech.section.location')}>
                                    <Stack spacing={1.5}>
                                        <Row label={t('tech.location.area')}>{technician.area || t('tech.common.na')}</Row>
                                        {technician.latitude != null && technician.longitude != null && (
                                            <Row label={t('tech.location.coordinates')}>
                                                {technician.latitude}, {technician.longitude}
                                            </Row>
                                        )}
                                        {technician.location_updated_at && (
                                            <Row label={t('tech.location.lastUpdate')}>
                                                {safeFormatDate(technician.location_updated_at)}
                                            </Row>
                                        )}
                                        {hasLive && (
                                            <>
                                                <Typography variant="body2" component="div"
                                                            sx={{ display: 'flex', alignItems: 'center', gap: 0.75 }}>
                                                    <LiveIcon sx={{ fontSize: 16, color: SEA }} />
                                                    <strong>{t('tech.location.live')}</strong>{' '}
                                                    {technician.live_latitude}, {technician.live_longitude}
                                                </Typography>
                                                {technician.live_location_updated_at && (
                                                    <Row label={t('tech.location.liveUpdated')}>
                                                        {safeFormatDate(technician.live_location_updated_at)}
                                                    </Row>
                                                )}
                                            </>
                                        )}
                                        <Row label={t('tech.location.presence')}>
                                            {technician.is_online ? t('tech.location.online') : t('tech.location.offline')}
                                        </Row>
                                        {technician.last_activity_at && (
                                            <Typography variant="body2" display="flex" alignItems="center" gap={1}>
                                                <CalendarIcon sx={{ fontSize: 16, color: 'text.secondary' }} />
                                                <strong>{t('tech.location.lastActivity')}</strong>{' '}
                                                {safeFormatDate(technician.last_activity_at)}
                                            </Typography>
                                        )}
                                    </Stack>
                                </SectionCard>
                            </Stack>
                        </Grid>

                        {/* RIGHT COLUMN */}
                        <Grid item xs={12} md={6}>
                            <Stack spacing={3}>
                                {/* Account */}
                                <SectionCard icon={<AccountIcon />} title={t('tech.section.account')}>
                                    <Stack spacing={0.75}>
                                        <Box display="flex" alignItems="center" gap={0.75}>
                                            <Typography variant="body2"><strong>{t('tech.account.status')}</strong></Typography>
                                            <Chip size="small" label={user.status || t('tech.common.na')} color={chipColorFor(user.status)} />
                                        </Box>
                                        <Row label={t('tech.account.active')}>
                                            {user.is_active ? t('tech.common.yes') : t('tech.common.no')}
                                        </Row>
                                        <Row label={t('tech.account.phoneVerified')}>
                                            {user.phone_verified_at ? safeFormatDate(user.phone_verified_at) : t('tech.common.no')}
                                        </Row>
                                        <Row label={t('tech.account.emailVerified')}>
                                            {user.email_verified_at ? safeFormatDate(user.email_verified_at) : t('tech.common.no')}
                                        </Row>
                                        <Row label={t('tech.account.language')}>
                                            {(user.locale || 'en').toUpperCase()}
                                        </Row>
                                        <Row label={t('tech.account.joined')}>{safeFormatDate(user.created_at)}</Row>
                                        <Row label={t('tech.account.lastLogin')}>{safeFormatDate(user.last_login_at)}</Row>
                                        {user.last_login_device && (
                                            <Row label={t('tech.account.lastDevice')}>{user.last_login_device}</Row>
                                        )}
                                        {user.last_login_ip && (
                                            <Row label={t('tech.account.lastIp')}>{user.last_login_ip}</Row>
                                        )}
                                        {user.locked_until && (
                                            <Row label={t('tech.account.locked')}>{safeFormatDate(user.locked_until)}</Row>
                                        )}
                                    </Stack>
                                </SectionCard>

                                {/* Payout account */}
                                <SectionCard
                                    icon={<PaymentsIcon />}
                                    title={t('tech.section.payment')}
                                    action={payment && !payment.masked ? (
                                        <Tooltip title={t('tech.bio.copy')}>
                                            <IconButton size="small" onClick={() => handleCopyAccountNumber(payment.account_number)}>
                                                <CopyIcon fontSize="small" />
                                            </IconButton>
                                        </Tooltip>
                                    ) : null}
                                >
                                    {payment ? (
                                        <Stack spacing={0.75}>
                                            <Row label={t('tech.payment.type')}>
                                                {t(`tech.payment.type.${payment.account_type}`)}
                                            </Row>
                                            {payment.provider_name && (
                                                <Row label={t('tech.payment.provider')}>{payment.provider_name}</Row>
                                            )}
                                            <Row label={t('tech.payment.accountName')}>{payment.account_name}</Row>
                                            <Row label={t('tech.payment.accountNumber')}>
                                                <span style={{ fontFamily: 'monospace' }}>{payment.account_number}</span>
                                            </Row>
                                            {payment.updated_at && (
                                                <Row label={t('tech.payment.updated')}>{safeFormatDate(payment.updated_at)}</Row>
                                            )}
                                            {payment.masked && (
                                                <Alert severity="info" sx={{ borderRadius: 2, mt: 1 }}>
                                                    {t('tech.payment.masked')}
                                                </Alert>
                                            )}
                                        </Stack>
                                    ) : (
                                        <Typography variant="body2" color="text.secondary">
                                            {t('tech.payment.none')}
                                        </Typography>
                                    )}
                                </SectionCard>

                                {/* Service change requests */}
                                {serviceChanges && (
                                    <SectionCard icon={<ChangeIcon />} title={t('tech.section.serviceChanges')}>
                                        {blockedServices.length > 0 && (
                                            <Box mb={1.5}>
                                                <Typography variant="body2" fontWeight={700} mb={0.5}>
                                                    {t('tech.change.blockedServices')}
                                                </Typography>
                                                <Stack direction="row" spacing={0.5} flexWrap="wrap" useFlexGap>
                                                    {blockedServices.map((s) => (
                                                        <Chip key={s.id} size="small" color="error" variant="outlined"
                                                              label={language === 'sw' && s.swahili_name ? s.swahili_name : s.name} />
                                                    ))}
                                                </Stack>
                                            </Box>
                                        )}
                                        {serviceChanges.length > 0 ? (
                                            <Stack spacing={1.5}>{serviceChanges.map(renderServiceRequest)}</Stack>
                                        ) : (
                                            <Typography variant="body2" color="text.secondary">
                                                {t('tech.change.none')}
                                            </Typography>
                                        )}
                                    </SectionCard>
                                )}

                                {/* Location change requests */}
                                {locationChanges && (
                                    <SectionCard icon={<LocationIcon />} title={t('tech.section.locationChanges')}>
                                        {locationChanges.length > 0 ? (
                                            <Stack spacing={1.5}>{locationChanges.map(renderLocationRequest)}</Stack>
                                        ) : (
                                            <Typography variant="body2" color="text.secondary">
                                                {t('tech.change.none')}
                                            </Typography>
                                        )}
                                    </SectionCard>
                                )}

                                {/* Portfolio */}
                                {portfolios.length > 0 && (
                                    <SectionCard icon={<ImageIcon />} title={t('tech.section.portfolio', { n: portfolios.length })}>
                                        <Grid container spacing={1.5}>
                                            {portfolios.map((item, idx) => {
                                                const imgUrl = item?.image ? getImageUrl(item.image) : null;
                                                const key = item?.id ?? `port-${idx}`;
                                                return (
                                                    <Grid item xs={12} sm={6} key={key}>
                                                        <Box
                                                            sx={{
                                                                border: '1px solid', borderColor: 'divider',
                                                                borderRadius: 2, overflow: 'hidden',
                                                                bgcolor: 'action.hover',
                                                                cursor: imgUrl ? 'pointer' : 'default',
                                                                transition: 'all 0.2s',
                                                                '&:hover': imgUrl ? {
                                                                    borderColor: SEA,
                                                                    transform: 'scale(1.02)',
                                                                } : undefined,
                                                            }}
                                                            onClick={() => imgUrl && openImageModal(imgUrl, item?.description || 'Portfolio')}
                                                        >
                                                            {imgUrl && !imageErrors[`portfolio-${key}`] ? (
                                                                <img src={imgUrl} alt={item?.description || 'Portfolio'}
                                                                     style={{ width: '100%', height: 160, objectFit: 'cover', display: 'block' }}
                                                                     onError={() => handleImageError(`portfolio-${key}`)} />
                                                            ) : (
                                                                <Box sx={{
                                                                    height: 160, display: 'flex',
                                                                    alignItems: 'center', justifyContent: 'center',
                                                                    bgcolor: 'action.hover', color: 'text.disabled',
                                                                }}>
                                                                    <ImageIcon sx={{ fontSize: 48, opacity: 0.5 }} />
                                                                </Box>
                                                            )}
                                                            {item?.description && (
                                                                <Box sx={{ p: 1.5, bgcolor: 'background.paper' }}>
                                                                    <Typography variant="caption" color="text.secondary">
                                                                        {item.description}
                                                                    </Typography>
                                                                </Box>
                                                            )}
                                                        </Box>
                                                    </Grid>
                                                );
                                            })}
                                        </Grid>
                                    </SectionCard>
                                )}

                                {/* Subscription */}
                                <SectionCard icon={<SubscriptionsIcon />} title={t('tech.section.subscriptionHistory')}>
                                    {subscriptions.length > 0 ? (
                                        <Stack spacing={1.5}>
                                            {subscriptions.map((sub, idx) => (
                                                <Box key={sub?.id ?? `sub-${idx}`} sx={{
                                                    p: 2, bgcolor: 'action.hover', borderRadius: 2,
                                                    border: '1px solid', borderColor: 'divider',
                                                }}>
                                                    <Grid container spacing={1}>
                                                        <Grid item xs={12} sm={6}>
                                                            <Typography variant="body2" fontWeight={600}>
                                                                {t('tech.sub.plan', { name: sub?.rate_card?.name || t('tech.common.na') })}
                                                            </Typography>
                                                            <Box display="flex" alignItems="center" gap={0.5} mt={0.5}>
                                                                <Typography variant="body2">{t('tech.sub.statusLabel')}</Typography>
                                                                <Chip
                                                                    label={sub?.status || t('tech.common.na')}
                                                                    size="small"
                                                                    color={chipColorFor(sub?.status)}
                                                                />
                                                            </Box>
                                                            <Typography variant="body2">
                                                                {t('tech.sub.amount', {
                                                                    amount: sub?.amount_paid ?? 0,
                                                                    currency: sub?.currency || 'TZS',
                                                                })}
                                                            </Typography>
                                                        </Grid>
                                                        <Grid item xs={12} sm={6}>
                                                            <Row label={t('tech.sub.start')}>{safeFormatDate(sub?.start_date)}</Row>
                                                            <Row label={t('tech.sub.expiry')}>{safeFormatDate(sub?.expiry_date)}</Row>
                                                            <Row label={t('tech.sub.payment')}>
                                                                {sub?.payment_method || t('tech.common.na')}
                                                                {sub?.payment_reference ? ` (${sub.payment_reference})` : ''}
                                                            </Row>
                                                        </Grid>
                                                    </Grid>
                                                </Box>
                                            ))}
                                        </Stack>
                                    ) : (
                                        <Typography variant="body2" color="text.secondary">
                                            {t('tech.sub.none')}
                                        </Typography>
                                    )}

                                    <Divider sx={{ my: 1.5 }} />

                                    <Stack spacing={0.5}>
                                        <Box display="flex" alignItems="center" gap={0.5}>
                                            <Typography variant="body2">
                                                <strong>{t('tech.sub.currentStatus')}</strong>
                                            </Typography>
                                            <Chip
                                                label={user.subscription_status || t('tech.common.na')}
                                                size="small"
                                                color={chipColorFor(user.subscription_status)}
                                            />
                                        </Box>
                                        {user.subscription_expires_at && (
                                            <Row label={t('tech.sub.currentExpiry')}>
                                                {safeFormatDate(user.subscription_expires_at)}
                                            </Row>
                                        )}
                                    </Stack>
                                </SectionCard>
                            </Stack>
                        </Grid>
                    </Grid>
                </Box>
            </Paper>

            {/* ═══ APPROVE TECHNICIAN DIALOG ═══ */}
            <Dialog
                open={approveDialogOpen}
                onClose={closeApproveDialog}
                maxWidth="sm" fullWidth
                PaperProps={{ sx: { borderRadius: 3, bgcolor: 'background.paper' } }}
            >
                <DialogTitle sx={{ fontWeight: 700, color: 'text.primary' }}>
                    {t('tech.approve.title')}
                </DialogTitle>
                <DialogContent>
                    <DialogContentText color="text.secondary" sx={{ mb: 2 }}>
                        {t('tech.approve.confirmMsg')}{' '}
                        <strong>{user.name || t('tech.approve.thisTechnician')}</strong>?{' '}
                        {t('tech.approve.activateNote')}
                    </DialogContentText>
                    {approveProcessing && (
                        <Box sx={{ width: '100%', mt: 2 }}>
                            <Box display="flex" justifyContent="space-between" alignItems="center">
                                <Typography variant="body2" color="text.secondary">
                                    {t('tech.approve.processing')}
                                </Typography>
                                <Typography variant="body2" fontWeight={600} color={SEA}>
                                    {Math.round(approveProgress)}%
                                </Typography>
                            </Box>
                            <LinearProgress
                                variant="determinate"
                                value={approveProgress}
                                sx={{
                                    height: 8, borderRadius: 4, mt: 0.5,
                                    bgcolor: 'action.hover',
                                    '& .MuiLinearProgress-bar': { bgcolor: SALAT, borderRadius: 4 },
                                }}
                            />
                        </Box>
                    )}
                </DialogContent>
                <DialogActions sx={{ px: 3, pb: 2.5, pt: 1 }}>
                    <Button onClick={closeApproveDialog} disabled={approveProcessing} sx={{ fontWeight: 600 }}>
                        {t('tech.common.cancel')}
                    </Button>
                    <Button
                        onClick={confirmApprove}
                        variant="contained"
                        disabled={approveProcessing}
                        sx={{
                            borderRadius: 2, fontWeight: 700, textTransform: 'none',
                            bgcolor: SALAT, '&:hover': { bgcolor: DARK },
                        }}
                    >
                        {approveProcessing ? t('tech.approve.processingBtn') : t('tech.approve.confirmBtn')}
                    </Button>
                </DialogActions>
            </Dialog>

            {/* ═══ REVIEW CHANGE REQUEST DIALOG ═══ */}
            <Dialog
                open={Boolean(review)}
                onClose={closeReview}
                maxWidth="sm" fullWidth
                PaperProps={{ sx: { borderRadius: 3, bgcolor: 'background.paper' } }}
            >
                {review && (
                    <>
                        <DialogTitle sx={{ fontWeight: 700 }}>
                            {t(`tech.change.title.${review.action}`)}
                        </DialogTitle>
                        <DialogContent>
                            <DialogContentText color="text.secondary" sx={{ mb: 2 }}>
                                {review.action === 'reject'
                                    ? t(`tech.change.msg.reject.${review.kind}`)
                                    : t(`tech.change.msg.${review.action}`)}
                            </DialogContentText>

                            {review.action === 'reject' && (
                                <TextField
                                    autoFocus fullWidth multiline minRows={2} maxRows={5}
                                    label={t('tech.change.reasonLabel')}
                                    value={review.reason}
                                    onChange={(e) => setReview((r) => ({ ...r, reason: e.target.value, error: null }))}
                                    disabled={review.processing}
                                    inputProps={{ maxLength: 1000 }}
                                />
                            )}

                            {review.error && (
                                <Alert severity="error" sx={{ borderRadius: 2, mt: 2 }}>{review.error}</Alert>
                            )}
                        </DialogContent>
                        <DialogActions sx={{ px: 3, pb: 2.5, pt: 1 }}>
                            <Button onClick={closeReview} disabled={review.processing} sx={{ fontWeight: 600 }}>
                                {t('tech.common.cancel')}
                            </Button>
                            <Button
                                onClick={runReview}
                                variant="contained"
                                color={review.action === 'reject' ? 'error' : 'primary'}
                                disabled={review.processing}
                                sx={{
                                    borderRadius: 2, fontWeight: 700, textTransform: 'none',
                                    ...(review.action === 'approve' ? { bgcolor: SALAT, '&:hover': { bgcolor: DARK } } : {}),
                                }}
                            >
                                {review.processing
                                    ? t('tech.change.processing')
                                    : t(`tech.change.${review.action}`)}
                            </Button>
                        </DialogActions>
                    </>
                )}
            </Dialog>

            {/* ═══ IMAGE MODAL ═══ */}
            <Dialog
                open={imageModalOpen}
                onClose={closeImageModal}
                maxWidth="lg" fullWidth
                PaperProps={{
                    sx: {
                        bgcolor: 'rgba(0,0,0,0.92)',
                        borderRadius: { xs: 0, sm: 3 },
                        overflow: 'hidden',
                    },
                }}
            >
                <IconButton
                    onClick={closeImageModal}
                    sx={{
                        position: 'absolute', top: 16, right: 16,
                        color: '#fff', zIndex: 10,
                        bgcolor: 'rgba(0,0,0,0.5)',
                        '&:hover': { bgcolor: 'rgba(0,0,0,0.7)' },
                    }}
                >
                    <CloseIcon />
                </IconButton>
                <DialogContent sx={{
                    display: 'flex', alignItems: 'center', justifyContent: 'center',
                    minHeight: { xs: '60vh', sm: '80vh' }, p: 2,
                }}>
                    {imageModalSrc && (
                        <img
                            src={imageModalSrc}
                            alt={imageModalAlt || 'Image'}
                            style={{
                                maxWidth: '100%', maxHeight: '85vh',
                                objectFit: 'contain', borderRadius: 4,
                            }}
                        />
                    )}
                </DialogContent>
            </Dialog>
        </Box>
    );
};

export default TechnicianDetails;