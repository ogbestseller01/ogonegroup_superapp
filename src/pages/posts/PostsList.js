// src/pages/posts/PostsList.js
import React, { useEffect, useState } from 'react';
import {
    Box, Paper, Typography, Button, Table, TableBody, TableCell,
    TableContainer, TableHead, TableRow, TablePagination, IconButton, Chip,
    Menu, MenuItem, Dialog, DialogTitle, DialogContent, DialogActions,
    CircularProgress, useMediaQuery, useTheme, Card, Stack, Tabs, Tab,
    DialogContentText,
} from '@mui/material';
import {
    Refresh as RefreshIcon, MoreVert as MoreVertIcon, Delete as DeleteIcon,
    Visibility as ViewIcon, Edit as EditIcon, Add as AddIcon,
    Publish as PublishIcon, Drafts as DraftIcon,
} from '@mui/icons-material';
import { postService } from 'services/post.service';
import { usePermissions } from 'hooks/usePermissions';
import { useLanguage } from 'context/LanguageContext';
import { showSnackbar } from 'utils/snackbar';
import { tPost } from './postslang';
import { format } from 'date-fns';

import MultiImageCarousel from '../../components/common/MultiImageCarousel';
import PostFormDialog from './PostFormDialog';
import { getImageUrl, normalizePost, normalizePosts } from 'utils/postMedia';

const STATUS_TABS = ['all', 'published', 'draft'];

const StatusChip = ({ status, t }) => (
    <Chip
        size="small"
        label={status === 'draft' ? t('post.status.draft') : t('post.status.published')}
        color={status === 'draft' ? 'warning' : 'success'}
        variant={status === 'draft' ? 'filled' : 'outlined'}
    />
);

const PostsList = () => {
    const theme = useTheme();
    const showTableView = useMediaQuery(theme.breakpoints.up('md'));

    const { language } = useLanguage();
    const t = (key, replacements) => tPost(language, key, replacements);

    const { can } = usePermissions();
    const canView = can('posts.view');
    const canDelete = can('posts.delete');
    const canEdit = can('posts.edit') || can('posts.create');

    const [posts, setPosts] = useState([]);
    const [loading, setLoading] = useState(false);
    const [total, setTotal] = useState(0);
    const [page, setPage] = useState(0);
    const [rowsPerPage, setRowsPerPage] = useState(10);
    const [statusFilter, setStatusFilter] = useState('all');

    const [selectedPost, setSelectedPost] = useState(null);
    const [openViewDialog, setOpenViewDialog] = useState(false);
    const [actionMenu, setActionMenu] = useState(null);
    const [selectedPostForMenu, setSelectedPostForMenu] = useState(null);

    const [formOpen, setFormOpen] = useState(false);
    const [formInitial, setFormInitial] = useState(null);
    const [formSubmitting, setFormSubmitting] = useState(false);

    const [confirmDialog, setConfirmDialog] = useState({ open: false, title: '', message: '', action: null });

    const loadPosts = async () => {
        if (!canView) return;
        setLoading(true);
        try {
            const params = { page: page + 1, per_page: rowsPerPage };
            if (statusFilter !== 'all') params.status = statusFilter;

            // Admin endpoint so drafts are included.
            const response = await postService.getAllPostsAdmin(params);
            if (response?.data?.status === 'success') {
                const data = response.data.data;
                if (data && data.data) {
                    setPosts(normalizePosts(data.data));
                    setTotal(data.total || 0);
                } else if (Array.isArray(data)) {
                    setPosts(normalizePosts(data));
                    setTotal(data.length);
                }
            }
        } catch (err) {
            showSnackbar({ type: 'error', message: t('post.toast.loadFailed') });
        } finally {
            setLoading(false);
        }
    };

    useEffect(() => { if (canView) loadPosts(); /* eslint-disable-next-line */ }, [page, rowsPerPage, statusFilter, canView]);

    const handleViewPost = async (post) => {
        try {
            const response = await postService.getPost(post.id);
            setSelectedPost(normalizePost(response.data.data));
        } catch {
            setSelectedPost(post);
        }
        setOpenViewDialog(true);
    };

    const submitForm = async (payload) => {
        setFormSubmitting(true);
        try {
            if (formInitial?.id) await postService.updatePost(formInitial.id, payload);
            else await postService.createPost(payload);
            setFormOpen(false);
            await loadPosts();
            showSnackbar({
                type: 'success',
                message: payload.status === 'draft' ? t('post.toast.draftSaved') : t('post.toast.saved'),
            });
        } catch (err) {
            showSnackbar({
                type: 'error',
                message: err?.response?.data?.message || t('post.toast.saveFailed'),
            });
        } finally {
            setFormSubmitting(false);
        }
    };

    const changeStatus = async (post, status) => {
        try {
            await postService.updatePost(post.id, { status });
            showSnackbar({
                type: 'success',
                message: status === 'published' ? t('post.toast.published') : t('post.toast.unpublished'),
            });
            await loadPosts();
        } catch (err) {
            showSnackbar({
                type: 'error',
                message: err?.response?.data?.message || t('post.toast.saveFailed'),
            });
        }
    };

    const handleDeletePost = async (id) => {
        try {
            await postService.deletePost(id);
            showSnackbar({ type: 'success', message: t('post.toast.deleteSuccess') });
            await loadPosts();
        } catch (err) {
            showSnackbar({ type: 'error', message: t('post.toast.deleteFailed') });
        }
    };

    const handleAction = (type) => {
        const target = selectedPostForMenu;
        setActionMenu(null);
        if (!target) return;
        if (type === 'view') return handleViewPost(target);
        if (type === 'edit') { setFormInitial(target); setFormOpen(true); return; }
        if (type === 'publish') return changeStatus(target, 'published');
        if (type === 'unpublish') return changeStatus(target, 'draft');
        if (type === 'delete') {
            setConfirmDialog({
                open: true,
                title: t('post.delete.title'),
                message: t('post.delete.messageGeneric'),
                action: () => handleDeletePost(target.id),
            });
        }
    };

    const openMenu = (e, post) => { setSelectedPostForMenu(post); setActionMenu(e.currentTarget); };
    const postStatus = (post) => post.status || 'published';
    const techName = (post) => post.technician?.name || post.technician?.user?.name || t('post.common.unknown');

    const Thumb = ({ post, size }) => (
        post.images?.length > 0
            ? <img src={getImageUrl(post.images[0])} alt="" style={{ width: size, height: size, borderRadius: 8, objectFit: 'cover' }} />
            : <Box sx={{ width: size, height: size, borderRadius: 2, bgcolor: 'action.hover', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
                <Typography variant="caption" color="text.secondary">{t('post.common.noImage')}</Typography>
            </Box>
    );

    if (!canView) return <Typography p={3}>{t('post.accessDenied')}</Typography>;

    return (
        <Box sx={{ p: { xs: 1.5, sm: 2.5 }, bgcolor: 'background.default' }}>
            <Paper elevation={0} sx={{ borderRadius: 3, overflow: 'hidden', border: '1px solid', borderColor: 'divider' }}>
                <Box sx={{ p: 3, borderBottom: '1px solid', borderColor: 'divider', display: 'flex', justifyContent: 'space-between', flexWrap: 'wrap', gap: 2 }}>
                    <Typography variant="h5" fontWeight={800}>{t('post.header.title')}</Typography>
                    <Stack direction="row" spacing={2}>
                        {canEdit && (
                            <Button variant="outlined" startIcon={<AddIcon />} onClick={() => { setFormInitial(null); setFormOpen(true); }}>
                                {t('post.common.create')}
                            </Button>
                        )}
                        <Button variant="contained" startIcon={<RefreshIcon />} onClick={loadPosts} disabled={loading}>
                            {t('post.common.refresh')}
                        </Button>
                    </Stack>
                </Box>

                <Tabs
                    value={statusFilter}
                    onChange={(e, v) => { setStatusFilter(v); setPage(0); }}
                    sx={{ px: 2, borderBottom: '1px solid', borderColor: 'divider' }}
                >
                    {STATUS_TABS.map((s) => (
                        <Tab
                            key={s}
                            value={s}
                            sx={{ textTransform: 'none', fontWeight: 600 }}
                            label={s === 'all' ? t('post.filter.all') : t(`post.status.${s}`)}
                        />
                    ))}
                </Tabs>

                {showTableView ? (
                    <TableContainer>
                        <Table>
                            <TableHead>
                                <TableRow>
                                    <TableCell>{t('post.table.col.post')}</TableCell>
                                    <TableCell>{t('post.table.col.technician')}</TableCell>
                                    <TableCell>{t('post.table.col.status')}</TableCell>
                                    <TableCell>{t('post.table.col.likes')}</TableCell>
                                    <TableCell>{t('post.table.col.comments')}</TableCell>
                                    <TableCell>{t('post.table.col.created')}</TableCell>
                                    <TableCell>{t('post.table.col.actions')}</TableCell>
                                </TableRow>
                            </TableHead>
                            <TableBody>
                                {loading ? (
                                    <TableRow><TableCell colSpan={7} align="center"><CircularProgress /></TableCell></TableRow>
                                ) : posts.length === 0 ? (
                                    <TableRow><TableCell colSpan={7} align="center">{t('post.table.noFound')}</TableCell></TableRow>
                                ) : posts.map((post) => (
                                    <TableRow key={post.id} hover>
                                        <TableCell>
                                            <Box sx={{ display: 'flex', gap: 1, alignItems: 'center' }}>
                                                <Thumb post={post} size={48} />
                                                {post.images?.length > 1 && (
                                                    <Chip size="small" label={`+${post.images.length - 1}`} />
                                                )}
                                            </Box>
                                        </TableCell>
                                        <TableCell>{techName(post)}</TableCell>
                                        <TableCell><StatusChip status={postStatus(post)} t={t} /></TableCell>
                                        <TableCell>{post.likes_count ?? 0}</TableCell>
                                        <TableCell>{post.comments_count ?? 0}</TableCell>
                                        <TableCell>{format(new Date(post.created_at), 'MMM d, yyyy')}</TableCell>
                                        <TableCell>
                                            <IconButton onClick={(e) => openMenu(e, post)}><MoreVertIcon /></IconButton>
                                        </TableCell>
                                    </TableRow>
                                ))}
                            </TableBody>
                        </Table>
                    </TableContainer>
                ) : (
                    <Box p={2}>
                        {loading ? (
                            <Box textAlign="center"><CircularProgress /></Box>
                        ) : posts.length === 0 ? (
                            <Typography align="center" color="text.secondary">{t('post.table.noFound')}</Typography>
                        ) : posts.map((post) => (
                            <Card key={post.id} sx={{ mb: 2, p: 2 }}>
                                <Box display="flex" gap={2} alignItems="center">
                                    <Thumb post={post} size={72} />
                                    <Box flex={1}>
                                        <Typography fontWeight="bold">{techName(post)}</Typography>
                                        <Typography variant="caption" display="block">
                                            {format(new Date(post.created_at), 'MMM d')}
                                        </Typography>
                                        <Box mt={0.5}><StatusChip status={postStatus(post)} t={t} /></Box>
                                    </Box>
                                    <IconButton onClick={(e) => openMenu(e, post)}><MoreVertIcon /></IconButton>
                                </Box>
                            </Card>
                        ))}
                    </Box>
                )}

                <TablePagination
                    component="div"
                    count={total}
                    rowsPerPage={rowsPerPage}
                    page={page}
                    onPageChange={(e, p) => setPage(p)}
                    onRowsPerPageChange={(e) => { setRowsPerPage(parseInt(e.target.value, 10)); setPage(0); }}
                />
            </Paper>

            <Menu anchorEl={actionMenu} open={Boolean(actionMenu)} onClose={() => setActionMenu(null)}>
                <MenuItem onClick={() => handleAction('view')}><ViewIcon sx={{ mr: 1 }} /> {t('post.menu.viewPost')}</MenuItem>
                {canEdit && <MenuItem onClick={() => handleAction('edit')}><EditIcon sx={{ mr: 1 }} /> {t('post.menu.edit')}</MenuItem>}
                {canEdit && selectedPostForMenu && postStatus(selectedPostForMenu) === 'draft' && (
                    <MenuItem onClick={() => handleAction('publish')}><PublishIcon sx={{ mr: 1 }} /> {t('post.menu.publish')}</MenuItem>
                )}
                {canEdit && selectedPostForMenu && postStatus(selectedPostForMenu) === 'published' && (
                    <MenuItem onClick={() => handleAction('unpublish')}><DraftIcon sx={{ mr: 1 }} /> {t('post.menu.unpublish')}</MenuItem>
                )}
                {canDelete && (
                    <MenuItem onClick={() => handleAction('delete')} sx={{ color: 'error.main' }}>
                        <DeleteIcon sx={{ mr: 1 }} /> {t('post.menu.delete')}
                    </MenuItem>
                )}
            </Menu>

            <Dialog open={openViewDialog} onClose={() => setOpenViewDialog(false)} maxWidth="md" fullWidth>
                {selectedPost && (
                    <Box>
                        <DialogTitle>
                            <Stack direction="row" spacing={1} alignItems="center">
                                <span>{t('post.dialog.title')}</span>
                                <StatusChip status={postStatus(selectedPost)} t={t} />
                            </Stack>
                        </DialogTitle>
                        <DialogContent dividers>
                            {selectedPost.images?.length > 0 ? (
                                <MultiImageCarousel images={selectedPost.images} height={400} fit="contain" showThumbnails />
                            ) : (
                                <Typography color="text.secondary">{t('post.common.noImage')}</Typography>
                            )}
                        </DialogContent>
                        <DialogActions>
                            <Button onClick={() => setOpenViewDialog(false)}>{t('post.common.close')}</Button>
                        </DialogActions>
                    </Box>
                )}
            </Dialog>

            <PostFormDialog
                open={formOpen}
                onClose={() => setFormOpen(false)}
                onSubmit={submitForm}
                initialData={formInitial}
                submitting={formSubmitting}
                canEdit={canEdit}
            />

            <Dialog open={confirmDialog.open} onClose={() => setConfirmDialog({ ...confirmDialog, open: false })}>
                <DialogTitle>{confirmDialog.title}</DialogTitle>
                <DialogContent><DialogContentText>{confirmDialog.message}</DialogContentText></DialogContent>
                <DialogActions>
                    <Button onClick={() => setConfirmDialog({ ...confirmDialog, open: false })}>{t('post.common.cancel')}</Button>
                    <Button
                        color="error"
                        onClick={() => { confirmDialog.action?.(); setConfirmDialog({ ...confirmDialog, open: false }); }}
                    >
                        {t('post.common.delete')}
                    </Button>
                </DialogActions>
            </Dialog>
        </Box>
    );
};

export default PostsList;