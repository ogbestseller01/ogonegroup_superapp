// src/pages/jobs/ReassignDialog.js
import React, { useEffect, useState } from 'react';
import {
    Alert, Autocomplete, Box, Button, Chip, CircularProgress, Dialog, DialogActions,
    DialogContent, DialogTitle, Stack, TextField, Typography,
} from '@mui/material';
import { AttachFile as AttachIcon, SwapHoriz as SwapIcon } from '@mui/icons-material';
import { toast } from 'react-toastify';

import { useLanguage } from 'context/LanguageContext';
import { useJobReassignment } from 'hooks/useJobReassignment';
import { tReassign } from './reassignlang';

const MAX_FILES = 5;
const MAX_BYTES = 5 * 1024 * 1024;
const ACCEPT = '.pdf,.xls,.xlsx,.csv,.doc,.docx,.txt,.jpg,.jpeg,.png';

export default function ReassignDialog({ job, onClose, onSuccess }) {
    const { language } = useLanguage();
    const t = (key) => tReassign(language, key);
    const { getTechnicians, getHistory, reassign } = useJobReassignment();

    const [technicians, setTechnicians] = useState([]);
    const [info, setInfo] = useState(null);
    const [technician, setTechnician] = useState(null);
    const [description, setDescription] = useState('');
    const [files, setFiles] = useState([]);
    const [loading, setLoading] = useState(false);
    const [busy, setBusy] = useState(false);

    const jobId = job?.id;

    useEffect(() => {
        if (!jobId) return undefined;
        let active = true;

        setTechnicians([]);
        setInfo(null);
        setTechnician(null);
        setDescription('');
        setFiles([]);
        setLoading(true);

        Promise.all([getTechnicians(jobId), getHistory(jobId)])
            .then(([list, history]) => {
                if (!active) return;
                setTechnicians(list);
                setInfo(history);
            })
            .catch((e) => active && toast.error(e?.response?.data?.message || t('loadFail')))
            .finally(() => active && setLoading(false));

        return () => { active = false; };
    }, [jobId]);

    const handleFiles = (event) => {
        const next = [...files, ...Array.from(event.target.files || [])];
        event.target.value = '';
        if (next.length > MAX_FILES || next.some((f) => f.size > MAX_BYTES)) {
            toast.error(t('fileLimit'));
            return;
        }
        setFiles(next);
    };

    const handleSubmit = async () => {
        setBusy(true);
        try {
            await reassign(jobId, { technicianId: technician.id, description: description.trim(), files });
            toast.success(t('success'));
            onSuccess();
        } catch (e) {
            const data = e?.response?.data;
            const firstError = data?.errors ? Object.values(data.errors).flat()[0] : null;
            toast.error(firstError || data?.message || t('fail'));
        } finally {
            setBusy(false);
        }
    };

    const canSubmit = !busy && !loading && technician && description.trim().length >= 5
        && info?.can_reassign;

    return (
        <Dialog open={!!job} onClose={busy ? undefined : onClose} maxWidth="sm" fullWidth>
            <DialogTitle>{t('dialogTitle')} {job?.job_number}</DialogTitle>
            <DialogContent dividers>
                {loading ? (
                    <Box display="flex" justifyContent="center" py={4}><CircularProgress /></Box>
                ) : (
                    <Stack spacing={2}>
                        <Alert severity="info" icon={<SwapIcon />}>
                            {t('currentOwner')}: <b>{info?.current_owner?.name || job?.technician?.name || '-'}</b>
                            {' · '}{info?.status || job?.status}
                        </Alert>

                        <Autocomplete
                            options={[...technicians].sort((a, b) => Number(b.offers_service) - Number(a.offers_service))}
                            value={technician}
                            onChange={(e, value) => setTechnician(value)}
                            groupBy={(o) => (o.offers_service ? t('offersService') : t('otherServices'))}
                            getOptionLabel={(o) => `${o.label} (${o.phone || '-'})`}
                            isOptionEqualToValue={(a, b) => a.id === b.id}
                            noOptionsText={t('noTechnicians')}
                            renderInput={(params) => <TextField {...params} label={t('newTechnician')} required />}
                        />

                        <TextField
                            label={t('description')} multiline minRows={3} required fullWidth
                            value={description} onChange={(e) => setDescription(e.target.value)}
                            helperText={t('descriptionHelp')} inputProps={{ maxLength: 2000 }}
                        />

                        <Box>
                            <Button component="label" variant="outlined" startIcon={<AttachIcon />}>
                                {t('addFiles')}
                                <input type="file" hidden multiple accept={ACCEPT} onChange={handleFiles} />
                            </Button>
                            <Typography variant="caption" display="block" color="text.secondary" mt={0.5}>{t('filesHelp')}</Typography>
                            <Box display="flex" flexWrap="wrap" gap={1} mt={1}>
                                {files.map((file, i) => (
                                    <Chip key={`${file.name}-${i}`} label={file.name} onDelete={() => setFiles(files.filter((_, x) => x !== i))} />
                                ))}
                            </Box>
                        </Box>

                        {info?.history?.length > 0 && (
                            <Box>
                                <Typography variant="subtitle2" gutterBottom>{t('history')}</Typography>
                                {info.history.map((h) => (
                                    <Typography key={h.id} variant="body2" color="text.secondary">
                                        {new Date(h.created_at).toLocaleString()}: {h.from?.name || '-'} → {h.to?.name || '-'} ({h.job_status})
                                    </Typography>
                                ))}
                            </Box>
                        )}
                    </Stack>
                )}
            </DialogContent>
            <DialogActions>
                <Button onClick={onClose} disabled={busy}>{t('cancel')}</Button>
                <Button variant="contained" color="warning" onClick={handleSubmit} disabled={!canSubmit}>
                    {busy ? <CircularProgress size={20} /> : t('submit')}
                </Button>
            </DialogActions>
        </Dialog>
    );
}
