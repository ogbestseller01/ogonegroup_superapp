// src/pages/appdownloadqr/AppDownloadQrList.js
import React, { useState, useEffect, useCallback } from 'react';
import {
    Box, Paper, Typography, Button, TextField, MenuItem, IconButton, Tooltip, Chip, Stack,
    Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TablePagination,
    Dialog, DialogTitle, DialogContent, DialogActions, CircularProgress, Switch, FormControlLabel,
} from '@mui/material';
import {
    Add as AddIcon, QrCode2 as QrIcon, Edit as EditIcon, Delete as DeleteIcon,
} from '@mui/icons-material';
import { appDownloadQrService } from 'services/appDownloadQr.service';
import { useAppDownloadQrManagement } from 'hooks/useAppDownloadQr';
import { usePermissions } from 'hooks/usePermissions';
import { useLanguage } from 'context/LanguageContext';
import { showSnackbar } from 'utils/snackbar';
import { tAppQr } from './appDownloadQrLang';

const VALIDITIES = ['day', 'week', 'month', 'quarter', 'half_year', 'year', 'never'];
const STATUS_COLOR = { active: 'success', expired: 'error', revoked: 'default' };

const emptyForm = { label: '', ios_url: '', android_url: '', validity: 'month', is_active: true };
const fmt = (v) => (v ? new Date(v).toLocaleString() : null);
const errorText = (err, fallback) => {
    const errors = err?.response?.data?.errors;
    return (errors && Object.values(errors)[0]?.[0]) || err?.response?.data?.message || fallback;
};

const AppDownloadQrList = () => {
    const { language } = useLanguage();
    const t = (k) => tAppQr(language, k);
    const { can } = usePermissions();
    const canView = can('app-download-qrs.view');
    const { createQr, updateQr, deleteQr } = useAppDownloadQrManagement();

    const [rows, setRows] = useState([]);
    const [stats, setStats] = useState({});
    const [total, setTotal] = useState(0);
    const [page, setPage] = useState(0);
    const [perPage, setPerPage] = useState(10);
    const [search, setSearch] = useState('');
    const [status, setStatus] = useState('');
    const [loading, setLoading] = useState(false);
    const [saving, setSaving] = useState(false);
    const [form, setForm] = useState(null); // null = dialog closed
    const [preview, setPreview] = useState(null);

    const load = useCallback(async () => {
        if (!canView) return;
        setLoading(true);
        try {
            const [list, s] = await Promise.all([
                appDownloadQrService.getQrs({
                    page: page + 1, per_page: perPage,
                    search: search || undefined, status: status || undefined,
                }),
                appDownloadQrService.getStats(),
            ]);
            setRows(list.data?.data?.data || []);
            setTotal(list.data?.data?.total || 0);
            setStats(s.data?.data || {});
        } catch (err) {
            showSnackbar({ type: 'error', message: errorText(err, 'Failed to load.') });
        } finally {
            setLoading(false);
        }
    }, [canView, page, perPage, search, status]);

    useEffect(() => {
        const id = setTimeout(load, 250);
        return () => clearTimeout(id);
    }, [load]);

    const set = (key) => (e) => setForm((f) => ({ ...f, [key]: e.target.value }));

    const submit = async (e) => {
        e.preventDefault();
        setSaving(true);
        const payload = {
            label: form.label.trim(),
            ios_url: form.ios_url.trim() || null,
            android_url: form.android_url.trim() || null,
        };
        if (form.validity) payload.validity = form.validity;
        try {
            if (form.id) await updateQr(form.id, { ...payload, is_active: form.is_active });
            else await createQr(payload);
            showSnackbar({ type: 'success', message: t('ok') });
            setForm(null);
            load();
        } catch (err) {
            showSnackbar({ type: 'error', message: errorText(err, t('failed')) });
        } finally {
            setSaving(false);
        }
    };

    const remove = async (qr) => {
        if (!window.confirm(t('confirm'))) return;
        try {
            await deleteQr(qr.id);
            showSnackbar({ type: 'success', message: t('ok') });
            load();
        } catch (err) {
            showSnackbar({ type: 'error', message: errorText(err, t('failed')) });
        }
    };

    const copy = async () => {
        try {
            await navigator.clipboard.writeText(preview.qr_payload);
            showSnackbar({ type: 'success', message: t('ok') });
        } catch (e) {
            showSnackbar({ type: 'error', message: t('failed') });
        }
    };

    const download = async () => {
        try {
            const res = await fetch(`${preview.qr_image_url}?size=1024`);
            if (!res.ok) throw new Error('image');
            const url = URL.createObjectURL(await res.blob());
            const a = document.createElement('a');
            a.href = url;
            a.download = `ogplus-qr-${preview.id}.svg`;
            a.click();
            URL.revokeObjectURL(url);
        } catch (e) {
            showSnackbar({ type: 'error', message: t('failed') });
        }
    };

    const print = () => {
        const w = window.open('', '_blank', 'width=480,height=640');
        if (!w) return;
        w.document.write(`<html><body style="font-family:Arial;text-align:center;padding:24px">
            <img src="${preview.qr_image_url}?size=640" width="320" height="320" onload="window.print()">
            <h2>${t('scanMe')}</h2></body></html>`);
        w.document.close();
    };

    if (!canView) return <Box p={3}><Typography color="error">{t('denied')}</Typography></Box>;

    return (
        <Box p={{ xs: 1.5, sm: 2.5 }}>
            <Paper variant="outlined" sx={{ borderRadius: 3, overflow: 'hidden' }}>
                <Stack spacing={2} p={2.5}>
                    <Stack direction="row" justifyContent="space-between" alignItems="center">
                        <Typography variant="h5" fontWeight={800}>{t('title')}</Typography>
                        {can('app-download-qrs.create') && (
                            <Button variant="contained" startIcon={<AddIcon />} onClick={() => setForm(emptyForm)}>
                                {t('add')}
                            </Button>
                        )}
                    </Stack>
                    <Stack direction="row" spacing={1} flexWrap="wrap">
                        {['total', 'active', 'expired', 'revoked'].map((k) => (
                            <Chip key={k} label={`${t(k)}: ${stats[k] ?? 0}`} />
                        ))}
                    </Stack>
                    <Stack direction={{ xs: 'column', sm: 'row' }} spacing={1.5}>
                        <TextField size="small" placeholder={t('search')} value={search}
                                   onChange={(e) => { setSearch(e.target.value); setPage(0); }} />
                        <TextField select size="small" value={status} sx={{ minWidth: 180 }}
                                   SelectProps={{ displayEmpty: true }}
                                   onChange={(e) => { setStatus(e.target.value); setPage(0); }}>
                            <MenuItem value="">{t('all')}</MenuItem>
                            {['active', 'expired', 'revoked'].map((s) => <MenuItem key={s} value={s}>{t(s)}</MenuItem>)}
                        </TextField>
                    </Stack>
                </Stack>

                <TableContainer>
                    <Table sx={{ minWidth: 750 }}>
                        <TableHead>
                            <TableRow>
                                {['label', 'expires', 'status', 'scans', 'clicks', 'actions'].map((k) => (
                                    <TableCell key={k} sx={{ fontWeight: 700 }}>{t(k)}</TableCell>
                                ))}
                            </TableRow>
                        </TableHead>
                        <TableBody>
                            {loading || rows.length === 0 ? (
                                <TableRow>
                                    <TableCell colSpan={6} align="center" sx={{ py: 6 }}>
                                        {loading ? <CircularProgress /> : t('empty')}
                                    </TableCell>
                                </TableRow>
                            ) : rows.map((qr) => (
                                <TableRow key={qr.id} hover>
                                    <TableCell>{qr.label}</TableCell>
                                    <TableCell>{fmt(qr.expires_at) || t('never')}</TableCell>
                                    <TableCell>
                                        <Chip size="small" color={STATUS_COLOR[qr.status]} label={t(qr.status)} />
                                    </TableCell>
                                    <TableCell>{qr.scans_count}</TableCell>
                                    <TableCell>{qr.ios_clicks} / {qr.android_clicks}</TableCell>
                                    <TableCell sx={{ whiteSpace: 'nowrap' }}>
                                        <Tooltip title="QR">
                                            <IconButton onClick={() => setPreview(qr)}><QrIcon /></IconButton>
                                        </Tooltip>
                                        {can('app-download-qrs.update') && (
                                            <IconButton onClick={() => setForm({
                                                id: qr.id, label: qr.label, ios_url: qr.ios_url || '',
                                                android_url: qr.android_url || '', validity: '', is_active: qr.is_active,
                                            })}><EditIcon /></IconButton>
                                        )}
                                        {can('app-download-qrs.delete') && (
                                            <IconButton onClick={() => remove(qr)}><DeleteIcon /></IconButton>
                                        )}
                                    </TableCell>
                                </TableRow>
                            ))}
                        </TableBody>
                    </Table>
                </TableContainer>
                <TablePagination component="div" count={total} page={page} rowsPerPage={perPage}
                                 rowsPerPageOptions={[5, 10, 25, 50]}
                                 onPageChange={(e, p) => setPage(p)}
                                 onRowsPerPageChange={(e) => { setPerPage(Number(e.target.value)); setPage(0); }} />
            </Paper>

            {/* CREATE / EDIT */}
            <Dialog open={!!form} onClose={() => setForm(null)} fullWidth maxWidth="sm">
                {form && (
                    <form onSubmit={submit}>
                        <DialogTitle>{form.id ? form.label : t('add')}</DialogTitle>
                        <DialogContent>
                            <Stack spacing={2} mt={1}>
                                <TextField label={t('label')} value={form.label} onChange={set('label')} required />
                                <TextField label={t('ios')} type="url" value={form.ios_url} onChange={set('ios_url')}
                                           placeholder="https://apps.apple.com/app/id..."
                                           helperText={t('iosHint')} />
                                <TextField label={t('android')} type="url" value={form.android_url}
                                           onChange={set('android_url')} placeholder="https://play.google.com/store/apps/details?id=..."
                                           helperText={t('androidHint')} />
                                <TextField select label={t('valid')} value={form.validity} onChange={set('validity')}
                                           SelectProps={{ displayEmpty: true }} InputLabelProps={{ shrink: true }}>
                                    {form.id && <MenuItem value="">{t('keep')}</MenuItem>}
                                    {VALIDITIES.map((v) => <MenuItem key={v} value={v}>{t(v)}</MenuItem>)}
                                </TextField>
                                {form.id && (
                                    <FormControlLabel label={t('active')} control={
                                        <Switch checked={form.is_active}
                                                onChange={(e) => setForm((f) => ({ ...f, is_active: e.target.checked }))} />
                                    } />
                                )}
                            </Stack>
                        </DialogContent>
                        <DialogActions>
                            <Button onClick={() => setForm(null)}>{t('cancel')}</Button>
                            <Button type="submit" variant="contained" disabled={saving}>{t('save')}</Button>
                        </DialogActions>
                    </form>
                )}
            </Dialog>

            {/* QR PREVIEW */}
            <Dialog open={!!preview} onClose={() => setPreview(null)} fullWidth maxWidth="xs">
                {preview && (
                    <>
                        <DialogTitle>{preview.label}</DialogTitle>
                        <DialogContent sx={{ textAlign: 'center' }}>
                            <Box sx={{ bgcolor: '#fff', p: 2, display: 'inline-block', borderRadius: 2 }}>
                                <img src={`${preview.qr_image_url}?size=512`} alt={preview.label} width={240} height={240} />
                            </Box>
                            <Typography variant="caption" display="block" sx={{ wordBreak: 'break-all' }}>
                                {preview.qr_payload}
                            </Typography>
                        </DialogContent>
                        <DialogActions sx={{ flexWrap: 'wrap' }}>
                            <Button onClick={copy}>{t('copy')}</Button>
                            <Button onClick={download}>{t('download')}</Button>
                            <Button onClick={print} variant="contained">{t('print')}</Button>
                            <Button onClick={() => setPreview(null)}>{t('close')}</Button>
                        </DialogActions>
                    </>
                )}
            </Dialog>
        </Box>
    );
};

export default AppDownloadQrList;