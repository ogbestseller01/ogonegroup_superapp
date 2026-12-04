// src/pages/jobs/JobReassignments.js
import React, { useEffect, useState } from 'react';
import {
    Box, Button, Chip, CircularProgress, IconButton, MenuItem, Paper, Stack, Table, TableBody,
    TableCell, TableContainer, TableHead, TableRow, TextField, Tooltip, Typography,
} from '@mui/material';
import {
    Search as SearchIcon,
    Visibility as VisibilityIcon,
    VisibilityOff as VisibilityOffIcon,
} from '@mui/icons-material';
import { toast } from 'react-toastify';

import { useLanguage } from 'context/LanguageContext';
import { usePermissions } from 'hooks/usePermissions';
import { useJobReassignment } from 'hooks/useJobReassignment';
import { tReassign } from './reassignlang';

const PREVIEW_WORDS = 10;
const PREVIEW_CHARS = 80; // also cuts very long text that has few spaces

/** Short description with an eye icon to show more or less (one row at a time). */
function DescriptionCell({ text }) {
    const [open, setOpen] = useState(false);
    const full = (text || '').trim();

    if (!full) return '-';

    const words = full.split(/\s+/);
    let preview = words.slice(0, PREVIEW_WORDS).join(' ');
    if (preview.length > PREVIEW_CHARS) preview = preview.slice(0, PREVIEW_CHARS).trimEnd();
    const isLong = words.length > PREVIEW_WORDS || full.length > PREVIEW_CHARS;
    const label = open ? 'Show less' : 'Show more';

    return (
        <Stack direction="row" spacing={0.5} alignItems="flex-start">
            <Typography
                variant="body2"
                sx={{
                    flexGrow: 1,
                    fontSize: 12,
                    lineHeight: 1.5,
                    wordBreak: 'break-word',
                    whiteSpace: open ? 'pre-wrap' : 'normal',
                    ...(open && { maxHeight: 180, overflowY: 'auto', pr: 0.5 }),
                }}
            >
                {!isLong || open ? full : `${preview}…`}
            </Typography>
            {isLong && (
                <Tooltip title={label}>
                    <IconButton size="small" color="primary" aria-label={label} aria-expanded={open} onClick={() => setOpen((v) => !v)}>
                        {open ? <VisibilityOffIcon fontSize="small" /> : <VisibilityIcon fontSize="small" />}
                    </IconButton>
                </Tooltip>
            )}
        </Stack>
    );
}

export default function JobReassignments() {
    const { language } = useLanguage();
    const t = (key) => tReassign(language, key);
    const { can } = usePermissions();
    const { reassignments, loading, getReassignments, downloadAttachment } = useJobReassignment();

    const [search, setSearch] = useState('');
    const [applied, setApplied] = useState('');
    const [limit, setLimit] = useState(20);

    const allowed = can('jobs.reassignments.view') || can('jobs.reassign');
    const rows = reassignments || [];

    useEffect(() => {
        if (allowed) getReassignments({ search: applied || undefined, limit });
    }, [applied, limit, allowed]);

    const download = (id, file) =>
        downloadAttachment(id, file).catch(() => toast.error(t('downloadFail')));

    if (!allowed) return <Typography>403</Typography>;

    return (
        <Paper elevation={0} sx={{ borderRadius: 3, border: '1px solid', borderColor: 'divider', overflow: 'hidden' }}>
            <Stack direction="row" spacing={2} sx={{ p: 2 }} flexWrap="wrap" useFlexGap alignItems="center">
                <Typography variant="h6" fontWeight={600} sx={{ flexGrow: 1 }}>{t('title')}</Typography>
                <TextField size="small" placeholder={t('search')} value={search} onChange={(e) => setSearch(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && setApplied(search.trim())} sx={{ minWidth: 240 }} />
                <TextField select size="small" label={t('rows')} value={limit} onChange={(e) => setLimit(Number(e.target.value))} sx={{ width: 100 }}>
                    {[20, 50, 100].map((n) => <MenuItem key={n} value={n}>{n}</MenuItem>)}
                </TextField>
                <Button variant="contained" startIcon={<SearchIcon />} onClick={() => setApplied(search.trim())}>{t('searchButton')}</Button>
            </Stack>

            {loading ? (
                <Box py={6} textAlign="center"><CircularProgress /></Box>
            ) : rows.length === 0 ? (
                <Box py={6} textAlign="center"><Typography color="text.secondary">{t('empty')}</Typography></Box>
            ) : (
                <TableContainer>
                    <Table size="small">
                        <TableHead sx={{ backgroundColor: 'action.hover' }}>
                            <TableRow>
                                {['job', 'from', 'to', 'owner', 'status', 'description', 'files', 'by', 'date'].map((key) => (
                                    <TableCell key={key} sx={{ fontWeight: 700 }}>{t(key)}</TableCell>
                                ))}
                            </TableRow>
                        </TableHead>
                        <TableBody>
                            {rows.map((r) => (
                                <TableRow key={r.id} hover>
                                    <TableCell>{r.job_number || r.job_id}</TableCell>
                                    <TableCell>{r.from?.name || '-'}</TableCell>
                                    <TableCell>{r.to?.name || '-'}</TableCell>
                                    <TableCell><b>{r.current_owner?.name || '-'}</b></TableCell>
                                    <TableCell><Chip size="small" label={r.current_status || r.job_status} /></TableCell>
                                    <TableCell sx={{ minWidth: 280, maxWidth: 320 }}>
                                        <DescriptionCell text={r.description} />
                                    </TableCell>
                                    <TableCell>
                                        {r.attachments?.length
                                            ? r.attachments.map((f) => <Chip key={f.index} size="small" variant="outlined" label={f.name} onClick={() => download(r.id, f)} sx={{ m: 0.25 }} />)
                                            : '-'}
                                    </TableCell>
                                    <TableCell>{r.reassigned_by || '-'}</TableCell>
                                    <TableCell>{new Date(r.created_at).toLocaleString()}</TableCell>
                                </TableRow>
                            ))}
                        </TableBody>
                    </Table>
                </TableContainer>
            )}
        </Paper>
    );
}