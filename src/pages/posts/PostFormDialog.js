// src/components/posts/PostFormDialog.jsx
import React, { useEffect, useRef, useState } from 'react';
import {
    Dialog, DialogTitle, DialogContent, DialogActions, Button,
    Box, Typography, IconButton, Stack, CircularProgress, Chip,
} from '@mui/material';
import {
    AddPhotoAlternate as AddPhotoIcon,
    Close as CloseIcon,
    Delete as DeleteIcon,
} from '@mui/icons-material';
import { getImageUrl, getPostImages } from 'utils/postMedia';

const MAX_IMAGES = 10;

const PostFormDialog = ({
                            open, onClose, onSubmit, initialData = null, submitting = false, canEdit = true,
                        }) => {
    const isEdit = Boolean(initialData?.id);
    const wasPublished = isEdit && (initialData?.status || 'published') === 'published';
    const isDraft = isEdit && initialData?.status === 'draft';

    const [newFiles, setNewFiles] = useState([]);
    const [newPreviews, setNewPreviews] = useState([]);
    const [keepImages, setKeepImages] = useState([]);
    const fileInputRef = useRef(null);

    useEffect(() => {
        if (!open) return;
        setNewFiles([]);
        setNewPreviews([]);
        setKeepImages(isEdit ? getPostImages(initialData) : []);
    }, [open, initialData, isEdit]);

    useEffect(() => {
        return () => {
            newPreviews.forEach((p) => URL.revokeObjectURL(p.url));
        };
    }, [newPreviews]);

    const totalImages = keepImages.length + newFiles.length;

    const handleFileChange = (e) => {
        let picked = Array.from(e.target.files || []);
        if (!picked.length) return;
        const room = MAX_IMAGES - totalImages;
        picked = picked.slice(0, Math.max(room, 0));
        if (picked.length) {
            const previews = picked.map((file) => ({ file, url: URL.createObjectURL(file) }));
            setNewFiles((prev) => [...prev, ...picked]);
            setNewPreviews((prev) => [...prev, ...previews]);
        }
        if (fileInputRef.current) fileInputRef.current.value = '';
    };

    const removeNewFile = (idx) => {
        setNewPreviews((prev) => {
            const target = prev[idx];
            if (target) URL.revokeObjectURL(target.url);
            return prev.filter((_, i) => i !== idx);
        });
        setNewFiles((prev) => prev.filter((_, i) => i !== idx));
    };

    const removeKept = (url) => setKeepImages((prev) => prev.filter((u) => u !== url));

    const submit = (status) => {
        onSubmit?.({
            images: newFiles,
            keep_images: keepImages,
            status,
        });
    };

    const busy = submitting;
    const draftLabel = wasPublished ? 'Move to Draft' : 'Save Draft';
    const primaryLabel = wasPublished ? 'Save Changes' : 'Publish';

    return (
        <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth="sm" PaperProps={{ sx: { borderRadius: 3 } }}>
            <DialogTitle sx={{ fontWeight: 700, pr: 6 }}>
                <Stack direction="row" spacing={1} alignItems="center">
                    <span>{isEdit ? 'Edit Post' : 'Create Post'}</span>
                    {isDraft && <Chip label="Draft" size="small" color="warning" />}
                </Stack>
                <IconButton onClick={onClose} size="small" sx={{ position: 'absolute', right: 12, top: 12 }} disabled={busy}>
                    <CloseIcon />
                </IconButton>
            </DialogTitle>

            <DialogContent dividers>
                <Typography variant="subtitle2" fontWeight={600} gutterBottom>
                    Images ({totalImages}/{MAX_IMAGES})
                </Typography>

                <Box sx={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(90px, 1fr))', gap: 1 }}>
                    {keepImages.map((url) => (
                        <Box key={`kept-${url}`} sx={{ position: 'relative', aspectRatio: '1 / 1', borderRadius: 1, overflow: 'hidden', bgcolor: 'action.hover' }}>
                            <Box component="img" src={getImageUrl(url)} alt="" sx={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                            {canEdit && (
                                <IconButton size="small" onClick={() => removeKept(url)} sx={{ position: 'absolute', top: 2, right: 2, bgcolor: 'rgba(0,0,0,0.55)', color: '#fff' }}>
                                    <DeleteIcon fontSize="small" />
                                </IconButton>
                            )}
                        </Box>
                    ))}

                    {newPreviews.map((p, idx) => (
                        <Box key={`new-${p.url}`} sx={{ position: 'relative', aspectRatio: '1 / 1', borderRadius: 1, overflow: 'hidden', bgcolor: 'action.hover' }}>
                            <Box component="img" src={p.url} alt="" sx={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                            <IconButton size="small" onClick={() => removeNewFile(idx)} sx={{ position: 'absolute', top: 2, right: 2, bgcolor: 'rgba(0,0,0,0.55)', color: '#fff' }}>
                                <DeleteIcon fontSize="small" />
                            </IconButton>
                        </Box>
                    ))}

                    {canEdit && totalImages < MAX_IMAGES && (
                        <Box
                            onClick={() => fileInputRef.current?.click()}
                            sx={{
                                aspectRatio: '1 / 1', borderRadius: 1, border: '2px dashed', borderColor: 'divider',
                                display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center',
                                cursor: 'pointer', color: 'text.secondary',
                                '&:hover': { borderColor: 'primary.main', color: 'primary.main' },
                            }}
                        >
                            <AddPhotoIcon />
                            <Typography variant="caption" sx={{ mt: 0.5 }}>Add</Typography>
                        </Box>
                    )}
                </Box>

                <input type="file" hidden multiple accept="image/*" ref={fileInputRef} onChange={handleFileChange} />

                <Typography variant="caption" color="text.secondary" sx={{ display: 'block', mt: 2 }}>
                    Drafts are saved privately and are not shown to users. Publishing requires at least one photo.
                </Typography>
            </DialogContent>

            <DialogActions sx={{ p: 2, gap: 1 }}>
                <Button onClick={onClose} disabled={busy} sx={{ textTransform: 'none', fontWeight: 600 }}>
                    Cancel
                </Button>
                <Button
                    variant="outlined"
                    onClick={() => submit('draft')}
                    disabled={busy || !canEdit}
                    sx={{ textTransform: 'none', fontWeight: 600, borderRadius: 2 }}
                >
                    {draftLabel}
                </Button>
                <Button
                    variant="contained"
                    onClick={() => submit('published')}
                    disabled={busy || !canEdit || totalImages === 0}
                    sx={{ textTransform: 'none', fontWeight: 700, borderRadius: 2 }}
                >
                    {busy ? <CircularProgress size={18} sx={{ color: '#fff' }} /> : primaryLabel}
                </Button>
            </DialogActions>
        </Dialog>
    );
};

export default PostFormDialog;