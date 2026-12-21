// src/pages/print_report/PrintReport.jsx
import React, { useEffect, useState, useMemo, useRef } from 'react';
import { createPortal } from 'react-dom';
import {
    Box, Paper, Typography, Button, TextField, MenuItem,
    Table, TableBody, TableCell, TableContainer, TableHead, TableRow,
    CircularProgress, Stack, InputAdornment, IconButton
} from '@mui/material';
import {
    Print as PrintIcon,
    Description as CsvIcon,
    TableChart as ExcelIcon,
    Refresh as RefreshIcon,
    Search as SearchIcon,
    Clear as ClearIcon,
} from '@mui/icons-material';
import { usePrintReportManagement } from 'hooks/usePrintReport';
import { reportService } from 'services/report.service';
import { useLanguage } from 'context/LanguageContext';
import { showSnackbar } from 'utils/snackbar';
import { format } from 'date-fns';
import { tReport } from './printreportslang';
import appConfig from '../../config';

const colors = appConfig.app.colors;

const V12_DOMAINS = ['jobs', 'tickets', 'general', 'customers'];

// Columns that must NOT appear in General (Technician Activity)
const GENERAL_HIDDEN_COLUMNS = new Set([
    'Job Numbers',
    'Request Descriptions',
    'Email',
    'Phone',
    'Online',
    'Verification',
    'Verification Status',
]);

const tOr = (t, key, fallback) => {
    const v = t(key);
    return (!v || v === key) ? fallback : v;
};

// Screen sizing + print weight (weights are normalized to 100% in print)
const getColumnMeta = (label) => {
    const l = String(label || '');

    if (l === 'No.') return { minWidth: 50, nowrap: true, printWeight: 3 };
    if (l === 'Technician' || l === 'Name') return { minWidth: 150, nowrap: false, printWeight: 9 };
    if (l === 'Area') return { minWidth: 150, nowrap: false, printWeight: 8 };
    if (l === 'Rating') return { minWidth: 70, nowrap: true, printWeight: 4 };
    if (l === 'Services Offered') return { minWidth: 220, nowrap: false, printWeight: 12 };
    if (l === 'Requests') return { minWidth: 70, nowrap: true, printWeight: 4 };
    if (l === 'Request Descriptions') return { minWidth: 260, nowrap: false, printWeight: 18 };
    if (l === 'Jobs') return { minWidth: 60, nowrap: true, printWeight: 4 };
    if (l === 'Job Numbers') return { minWidth: 160, nowrap: false, printWeight: 10 };
    if (l === 'Tickets') return { minWidth: 65, nowrap: true, printWeight: 4 };
    if (l === 'Reviews') return { minWidth: 65, nowrap: true, printWeight: 4 };
    if (l === 'Avg Review') return { minWidth: 75, nowrap: true, printWeight: 4 };
    if (l === 'Posts') return { minWidth: 60, nowrap: true, printWeight: 4 };
    if (l === 'Portfolios') return { minWidth: 75, nowrap: true, printWeight: 4 };
    if (l === 'Created At') return { minWidth: 130, nowrap: true, printWeight: 8 };

    // Other domains / customers
    if (l === 'Email') return { minWidth: 180, nowrap: false, printWeight: 18 };
    if (l === 'Phone') return { minWidth: 115, nowrap: true, printWeight: 8 };
    if (l === 'Online' || l === 'Active') return { minWidth: 70, nowrap: true, printWeight: 5 };
    if (l === 'Customer') return { minWidth: 140, nowrap: false, printWeight: 9 };
    if (l === 'Service') return { minWidth: 140, nowrap: false, printWeight: 9 };
    if (l.includes('Description') || l === 'Title') return { minWidth: 220, nowrap: false, printWeight: 15 };
    if (l === 'Job #' || l === 'Ticket #') return { minWidth: 120, nowrap: true, printWeight: 8 };
    if (l === 'Verification' || l === 'Verification Status') return { minWidth: 100, nowrap: true, printWeight: 5 };
    if (l === 'Status') return { minWidth: 100, nowrap: true, printWeight: 6 };

    return { minWidth: 110, nowrap: false, printWeight: 5 };
};

export default function PrintReport() {
    const { language } = useLanguage();
    const t = (key) => tReport(language, key);

    const { loading, getReportData, exportReport, clearError } = usePrintReportManagement();

    const DOMAINS = useMemo(() => [
        { value: 'users', label: t('report.domain.users') },
        { value: 'customers', label: tOr(t, 'report.domain.customers', 'Customers') },
        { value: 'technicians', label: t('report.domain.technicians') },
        { value: 'requests', label: t('report.domain.requests') },
        { value: 'jobs', label: t('report.domain.jobs') },
        { value: 'tickets', label: tOr(t, 'report.domain.tickets', 'Tickets') },
        { value: 'general', label: tOr(t, 'report.domain.general', 'General (Technician Activity)') },
        { value: 'reviews', label: t('report.domain.reviews') },
        { value: 'posts', label: t('report.domain.posts') },
    ], [language]);

    const ROLES = [
        { value: 'ADMINISTRATOR', label: 'Administrator' },
        { value: 'MANAGER', label: 'Manager' },
        { value: 'FUNDI', label: 'Fundi' },
        { value: 'CUSTOMER', label: 'Customer' },
        { value: 'MONITORING_OFFICER', label: 'Monitoring Officer' },
        { value: 'FINANCE', label: 'Finance' },
    ];

    const STATUS_OPTIONS = {
        jobs: [
            { value: 'pending', label: 'Pending' },
            { value: 'on-progress', label: 'On Progress' },
            { value: 'completed', label: 'Completed' },
        ],
        tickets: [
            { value: 'on-progress', label: 'On Progress' },
            { value: 'completed', label: 'Completed' },
        ],
        requests: [
            { value: 'pending', label: 'Pending' },
            { value: 'accepted', label: 'Accepted' },
            { value: 'rejected', label: 'Rejected' },
            { value: 'cancelled', label: 'Cancelled' },
        ],
        customers: [
            { value: 'active', label: 'Active' },
            { value: 'pending', label: 'Pending' },
            { value: 'suspended', label: 'Suspended' },
        ],
        general: [
            { value: 'approved', label: 'Approved' },
            { value: 'pending', label: 'Pending' },
        ],
    };

    const [domain, setDomain] = useState('users');
    const [dateFrom, setDateFrom] = useState(format(new Date(), 'yyyy-MM-01'));
    const [dateTo, setDateTo] = useState(format(new Date(), 'yyyy-MM-dd'));
    const [search, setSearch] = useState('');
    const [role, setRole] = useState('');
    const [status, setStatus] = useState('');
    const [exporting, setExporting] = useState(null);
    const [data, setData] = useState(null);
    const [v12Loading, setV12Loading] = useState(false);
    const latestRequest = useRef(0);

    const isV12 = V12_DOMAINS.includes(domain);

    const reportTitle = useMemo(() => {
        const domainName = DOMAINS.find(d => d.value === domain)?.label || 'Report';
        const roleName = domain === 'users' && role ? ` - ${ROLES.find(r => r.value === role)?.label}` : '';
        const statusName = status ? ` - ${status.toUpperCase()}` : '';
        const dateRange = `(${dateFrom} to ${dateTo})`;
        return `NearbyFundi - ${domainName}${roleName}${statusName} ${dateRange}`;
    }, [domain, role, status, dateFrom, dateTo, DOMAINS]);

    useEffect(() => {
        document.title = reportTitle;
        return () => { document.title = 'Nearby Fundi'; };
    }, [reportTitle]);

    const buildParams = () => {
        const params = { from: dateFrom, to: dateTo, search: search || undefined };
        if (isV12) params.type = domain;
        else params.domain = domain;
        if (domain === 'users' && role) params.role = role;
        if (status) params.status = status;
        return params;
    };

    const fetchReport = async () => {
        const requestId = ++latestRequest.current;
        clearError?.();
        setData(null);
        setV12Loading(isV12);

        let result;
        try {
            if (isV12) {
                const res = await reportService.getDetailed({ ...buildParams(), view: 'table' });
                result = res.data?.data ?? res.data;
            } else {
                result = await getReportData(buildParams());
            }
        } catch (err) {
            if (requestId === latestRequest.current) {
                showSnackbar({ type: 'error', message: err?.response?.data?.message || 'Failed to load report.' });
            }
        }

        if (requestId !== latestRequest.current) return;
        setData(result || { columns: [], rows: [] });
        setV12Loading(false);
    };

    // search included so the DOM (and PDF) always matches the export params
    useEffect(() => {
        fetchReport();
    }, [domain, dateFrom, dateTo, role, status, search]);

    const handleExport = async (fmt) => {
        setExporting(fmt);
        try {
            const params = { ...buildParams(), format: fmt };
            const res = isV12 ? await reportService.exportReport(params) : await exportReport(params);
            const url = window.URL.createObjectURL(new Blob([res.data]));
            const link = document.createElement('a');
            link.href = url;
            link.setAttribute('download', `report_${domain}_${format(new Date(), 'yyyyMMdd')}.${fmt}`);
            document.body.appendChild(link);
            link.click();
            link.remove();
            window.URL.revokeObjectURL(url);
            showSnackbar({ type: 'success', message: 'Report downloaded successfully.' });
        } catch (err) {
            showSnackbar({ type: 'error', message: 'Export failed. Please try again.' });
        } finally {
            setExporting(null);
        }
    };

    const handlePrint = () => window.print();

    // Defensive filtering for General (Technician Activity)
    const rawColumns = data?.columns || [];
    const columns = useMemo(() => {
        if (domain !== 'general') return rawColumns;
        return rawColumns.filter(c => !GENERAL_HIDDEN_COLUMNS.has(String(c.label)));
    }, [rawColumns, domain]);

    const rows = data?.rows || [];
    const statusOptions = STATUS_OPTIONS[domain];
    const isLoading = isV12 ? v12Loading : loading;

    const tableMinWidth = useMemo(() => {
        if (!columns.length) return 720;
        const total = columns.reduce((sum, col) => sum + getColumnMeta(col.label).minWidth, 0);
        return Math.max(total, 720);
    }, [columns]);

    // Normalize print weights to exactly 100%
    const printWidths = useMemo(() => {
        if (!columns.length) return {};
        const weights = columns.map(col => getColumnMeta(col.label).printWeight || 5);
        const sum = weights.reduce((a, b) => a + b, 0) || 1;
        const map = {};
        columns.forEach((col, i) => {
            map[col.key] = `${((weights[i] / sum) * 100).toFixed(2)}%`;
        });
        return map;
    }, [columns]);

    const selectSx = {
        '& .MuiOutlinedInput-root': {
            borderRadius: 2,
            bgcolor: 'action.hover',
            '& fieldset': { borderColor: 'transparent' },
            '&:hover fieldset': { borderColor: 'divider' }
        }
    };

    // Shared report document (used on screen AND in the print portal)
    const renderReportDocument = () => (
        <>
            {/* HEADER */}
            <Box display="flex" justifyContent="space-between" alignItems="flex-start" mb={4} pb={3} borderBottom="2px solid" borderColor="divider">
                <Stack direction="row" spacing={2.5} alignItems="center">
                    <img src="/logo.png" alt="OG ONE GROUP" style={{ height: 65, objectFit: 'contain' }} />
                    <Box>
                        <Typography variant="h5" fontWeight={900} color="text.primary" sx={{ '@media print': { color: 'black !important' }, letterSpacing: 0.5 }}>
                            OG ONE GROUP
                        </Typography>
                        <Typography variant="body2" color="text.secondary" sx={{ '@media print': { color: '#555 !important' } }}>
                            Nearby Fundi Management System
                        </Typography>
                    </Box>
                </Stack>
                <Box textAlign="right">
                    <Typography variant="caption" color="text.secondary" fontWeight={600} sx={{ '@media print': { color: '#666 !important' }, textTransform: 'uppercase' }}>
                        Generated On
                    </Typography>
                    <Typography variant="body2" fontWeight={600} sx={{ '@media print': { color: 'black !important' } }}>
                        {format(new Date(), 'MMMM dd, yyyy — HH:mm')}
                    </Typography>
                </Box>
            </Box>

            {/* TITLE BLOCK */}
            <Box mb={4} display="flex" justifyContent="space-between" alignItems="flex-end">
                <Box>
                    <Typography variant="h5" fontWeight={800} color={colors.sea || 'primary.main'} sx={{ '@media print': { color: 'black !important' }, mb: 0.5 }}>
                        {DOMAINS.find(d => d.value === domain)?.label}
                        {domain === 'users' && role && ` — ${ROLES.find(r => r.value === role)?.label}`}
                        {status && ` — ${status.toUpperCase()}`}
                    </Typography>
                    <Typography variant="body1" color="text.secondary" sx={{ '@media print': { color: '#555 !important' } }}>
                        Report Period: <strong>{dateFrom}</strong> to <strong>{dateTo}</strong>
                    </Typography>
                </Box>
            </Box>

            {/* DATA TABLE */}
            {isLoading ? (
                <Box display="flex" justifyContent="center" py={8}><CircularProgress /></Box>
            ) : rows.length === 0 ? (
                <Box textAlign="center" py={8} border="1px dashed" borderColor="divider" borderRadius={2}>
                    <Typography color="text.secondary">{t('report.noRecords')}</Typography>
                </Box>
            ) : (
                <TableContainer
                    className="print-table-container"
                    sx={{
                        border: '1px solid',
                        borderColor: 'divider',
                        borderRadius: 1,
                        overflowX: 'auto',
                        width: '100%',
                        '@media print': {
                            border: '1px solid #999 !important',
                            borderRadius: '0 !important',
                            overflow: 'visible !important',
                            width: '100% !important',
                            maxWidth: '100% !important',
                            p: '0 !important',
                            m: '0 !important',
                        }
                    }}
                >
                    <Table
                        className="print-table"
                        size="small"
                        sx={{
                            minWidth: `${tableMinWidth}px`,
                            width: '100%',
                            tableLayout: 'auto',
                            '@media print': {
                                minWidth: '0 !important',
                                width: '100% !important',
                                maxWidth: '100% !important',
                                tableLayout: 'fixed !important',
                                m: '0 !important',
                            }
                        }}
                    >
                        <TableHead>
                            <TableRow>
                                {columns.map((col) => {
                                    const meta = getColumnMeta(col.label);
                                    return (
                                        <TableCell
                                            key={col.key}
                                            sx={{
                                                minWidth: `${meta.minWidth}px`,
                                                fontWeight: 700,
                                                bgcolor: 'action.hover',
                                                py: 1.5,
                                                borderBottom: '2px solid',
                                                borderColor: 'divider',
                                                whiteSpace: meta.nowrap ? 'nowrap' : 'normal',
                                                wordBreak: 'normal',
                                                overflowWrap: 'break-word',
                                                verticalAlign: 'bottom',
                                                fontSize: '0.8rem',
                                                '@media print': {
                                                    width: printWidths[col.key] || 'auto',
                                                    minWidth: '0 !important',
                                                    maxWidth: 'none !important',
                                                    bgcolor: '#f5f5f5 !important',
                                                    color: 'black !important',
                                                    borderBottom: '2px solid #bbb !important',
                                                    whiteSpace: 'normal !important',
                                                    wordBreak: 'break-word !important',
                                                    overflowWrap: 'anywhere !important',
                                                    fontSize: '6.5pt !important',
                                                    lineHeight: 1.15,
                                                    py: '2px !important',
                                                    px: '2px !important',
                                                }
                                            }}
                                        >
                                            {col.label}
                                        </TableCell>
                                    );
                                })}
                            </TableRow>
                        </TableHead>
                        <TableBody>
                            {rows.map((row, idx) => (
                                <TableRow
                                    key={idx}
                                    sx={{
                                        '&:nth-of-type(even)': { bgcolor: 'action.hover' },
                                        '@media print': {
                                            pageBreakInside: 'avoid',
                                            '&:nth-of-type(even)': { bgcolor: '#fafafa !important' }
                                        }
                                    }}
                                >
                                    {columns.map((col) => {
                                        const meta = getColumnMeta(col.label);
                                        const value = row[col.key];
                                        return (
                                            <TableCell
                                                key={col.key}
                                                sx={{
                                                    minWidth: `${meta.minWidth}px`,
                                                    py: 1.5,
                                                    borderBottom: '1px solid',
                                                    borderColor: 'divider',
                                                    verticalAlign: 'top',
                                                    fontSize: '0.82rem',
                                                    whiteSpace: meta.nowrap ? 'nowrap' : 'normal',
                                                    wordBreak: 'normal',
                                                    overflowWrap: 'break-word',
                                                    '@media print': {
                                                        width: printWidths[col.key] || 'auto',
                                                        minWidth: '0 !important',
                                                        maxWidth: 'none !important',
                                                        color: 'black !important',
                                                        borderBottom: '1px solid #ddd !important',
                                                        whiteSpace: 'normal !important',
                                                        wordBreak: 'break-word !important',
                                                        overflowWrap: 'anywhere !important',
                                                        fontSize: '6.5pt !important',
                                                        lineHeight: 1.15,
                                                        py: '2px !important',
                                                        px: '2px !important',
                                                    }
                                                }}
                                            >
                                                {String(value ?? '—')}
                                            </TableCell>
                                        );
                                    })}
                                </TableRow>
                            ))}
                        </TableBody>
                    </Table>
                </TableContainer>
            )}

            {/* FOOTER */}
            <Box mt={5} pt={3} borderTop="1px solid" borderColor="divider" display="flex" justifyContent="space-between" alignItems="center" sx={{ '@media print': { borderTop: '1px solid #ccc !important', mt: '4mm !important', pt: '2mm !important' } }}>
                <Box>
                    <Typography variant="caption" color="text.secondary" sx={{ '@media print': { color: '#888 !important', fontSize: '7pt !important' } }}>
                        Confidential — For Management Use Only
                    </Typography>
                </Box>
                <Box>
                    <Typography variant="caption" color="text.secondary" fontWeight={600} sx={{ '@media print': { color: '#888 !important', fontSize: '7pt !important' } }}>
                        {t('report.totalRecords')}: <span style={{ color: 'black' }}>{rows.length}</span>
                    </Typography>
                </Box>
            </Box>
        </>
    );

    return (
        <>
            <Box
                className="print-root screen-only"
                sx={{
                    width: '100%',
                    p: { xs: 1.5, sm: 2.5 },
                    m: 0,
                    bgcolor: 'background.default',
                }}
            >
                {/* Filter Bar */}
                <Paper
                    elevation={0} className="no-print"
                    sx={{ width: '100%', borderRadius: 3, overflow: 'hidden', border: '1px solid', borderColor: 'divider', bgcolor: 'background.paper', mb: 3, p: { xs: 2, sm: 3 } }}
                >
                    <Stack direction={{ xs: 'column', sm: 'row' }} justifyContent="space-between" alignItems={{ xs: 'stretch', sm: 'center' }} spacing={2} mb={2.5}>
                        <Box>
                            <Typography variant="h5" fontWeight={800} color="text.primary">{t('report.title')}</Typography>
                            <Typography variant="body2" color="text.secondary" fontWeight={500}>{t('report.subtitle')}</Typography>
                        </Box>
                        <Stack direction="row" spacing={1} flexWrap="wrap">
                            <Button variant="outlined" size="small" startIcon={<PrintIcon />} onClick={handlePrint} sx={{ borderRadius: 2, fontWeight: 600 }}>
                                {t('report.print')}
                            </Button>
                            <Button variant="outlined" size="small" startIcon={<CsvIcon />} onClick={() => handleExport('csv')} disabled={exporting === 'csv'} sx={{ borderRadius: 2, fontWeight: 600 }}>
                                {exporting === 'csv' ? t('report.exporting') : t('report.exportCsv')}
                            </Button>
                            <Button variant="outlined" size="small" startIcon={<ExcelIcon />} onClick={() => handleExport('xlsx')} disabled={exporting === 'xlsx'} sx={{ borderRadius: 2, fontWeight: 600 }}>
                                {exporting === 'xlsx' ? t('report.exporting') : t('report.exportExcel')}
                            </Button>
                        </Stack>
                    </Stack>

                    <Stack direction={{ xs: 'column', md: 'row' }} spacing={1.5} alignItems={{ xs: 'stretch', md: 'center' }} flexWrap="wrap" useFlexGap>
                        <TextField
                            select size="small" value={domain} onChange={(e) => { setDomain(e.target.value); setRole(''); setStatus(''); }}
                            sx={{ minWidth: { xs: '100%', sm: 220 }, ...selectSx }}
                        >
                            {DOMAINS.map(d => <MenuItem key={d.value} value={d.value}>{d.label}</MenuItem>)}
                        </TextField>

                        {domain === 'users' && (
                            <TextField
                                select size="small" value={role} onChange={(e) => setRole(e.target.value)}
                                sx={{ minWidth: { xs: '100%', sm: 180 }, ...selectSx }}
                                label="Role" InputLabelProps={{ shrink: true }}
                            >
                                <MenuItem value="">All Roles</MenuItem>
                                {ROLES.map(r => <MenuItem key={r.value} value={r.value}>{r.label}</MenuItem>)}
                            </TextField>
                        )}

                        {statusOptions && (
                            <TextField
                                select size="small" value={status} onChange={(e) => setStatus(e.target.value)}
                                sx={{ minWidth: { xs: '100%', sm: 180 }, ...selectSx }}
                                label="Status" InputLabelProps={{ shrink: true }}
                            >
                                <MenuItem value="">All Statuses</MenuItem>
                                {statusOptions.map(s => (
                                    <MenuItem key={s.value} value={s.value}>{s.label}</MenuItem>
                                ))}
                            </TextField>
                        )}

                        <TextField type="date" size="small" label={t('report.dateFrom')} InputLabelProps={{ shrink: true }} value={dateFrom} onChange={(e) => setDateFrom(e.target.value)} sx={{ minWidth: { xs: '100%', sm: 160 } }} />
                        <TextField type="date" size="small" label={t('report.dateTo')} InputLabelProps={{ shrink: true }} value={dateTo} onChange={(e) => setDateTo(e.target.value)} sx={{ minWidth: { xs: '100%', sm: 160 } }} />

                        <TextField
                            size="small" placeholder={t('report.searchPlaceholder')} value={search} onChange={(e) => setSearch(e.target.value)}
                            InputProps={{
                                startAdornment: (<InputAdornment position="start"><SearchIcon fontSize="small" color="action" /></InputAdornment>),
                                endAdornment: search ? (<InputAdornment position="end"><IconButton size="small" onClick={() => setSearch('')}><ClearIcon fontSize="small" /></IconButton></InputAdornment>) : null,
                            }}
                            sx={{ minWidth: { xs: '100%', sm: 200 }, ...selectSx }}
                        />

                        <Box flexGrow={1} />
                        <Button
                            variant="contained" startIcon={<RefreshIcon />} onClick={fetchReport}
                            sx={{ borderRadius: 2, fontWeight: 700, textTransform: 'none', px: 3, boxShadow: 'none', bgcolor: colors.sea || '#0f766e', '&:hover': { bgcolor: colors.dark || '#0d5c56' } }}
                        >
                            {t('report.apply')}
                        </Button>
                    </Stack>
                </Paper>

                {/* On-screen report document */}
                <Paper
                    elevation={0} className="print-container screen-report"
                    sx={{
                        p: { xs: 4, sm: 6 },
                        borderRadius: 2,
                        border: '1px solid',
                        borderColor: 'divider',
                        bgcolor: 'background.paper',
                        color: 'text.primary',
                    }}
                >
                    {renderReportDocument()}
                </Paper>
            </Box>

            {/* Print-only portal directly under <body> — not clipped by layout wrappers */}
            {createPortal(
                <div className="print-portal">
                    <div className="print-page print-container">
                        {renderReportDocument()}
                    </div>
                </div>,
                document.body
            )}

            {/* Print CSS */}
            <style>{`
                .print-portal {
                    display: none;
                }

                @media print {
                    html, body {
                        width: 100% !important;
                        max-width: 100% !important;
                        margin: 0 !important;
                        padding: 0 !important;
                        background: white !important;
                        -webkit-print-color-adjust: exact !important;
                        print-color-adjust: exact !important;
                    }

                    /* Hide the entire app (sidebar, header, screen report, portals) */
                    body > *:not(.print-portal) {
                        display: none !important;
                    }

                    .print-portal {
                        display: block !important;
                        position: static !important;
                        width: 100% !important;
                        max-width: 100% !important;
                        margin: 0 !important;
                        padding: 0 !important;
                        overflow: visible !important;
                    }

                    .print-page {
                        width: 100% !important;
                        max-width: 100% !important;
                        margin: 0 !important;
                        padding: 3mm !important;
                        box-sizing: border-box !important;
                        background: white !important;
                        color: black !important;
                    }

                    .print-portal .print-table-container {
                        width: 100% !important;
                        max-width: 100% !important;
                        overflow: visible !important;
                        border: 1px solid #999 !important;
                        border-radius: 0 !important;
                        margin: 0 !important;
                        padding: 0 !important;
                    }

                    .print-portal .print-table {
                        width: 100% !important;
                        max-width: 100% !important;
                        min-width: 0 !important;
                        table-layout: fixed !important;
                        border-collapse: collapse !important;
                    }

                    .print-portal thead {
                        display: table-header-group !important;
                    }

                    .print-portal tr {
                        page-break-inside: avoid !important;
                        break-inside: avoid !important;
                    }

                    .print-portal th,
                    .print-portal td {
                        min-width: 0 !important;
                        max-width: none !important;
                        white-space: normal !important;
                        word-break: break-word !important;
                        overflow-wrap: anywhere !important;
                        padding: 2px !important;
                        font-size: 6.5pt !important;
                        line-height: 1.15 !important;
                    }

                    @page {
                        size: A4 landscape;
                        margin: 5mm;
                    }
                }
            `}</style>
        </>
    );
}