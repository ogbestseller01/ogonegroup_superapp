import api from './api';

const base = '/v28/admin/app-download-qrs';

export const appDownloadQrService = {
    getQrs: (params) => api.get(base, { params }),
    getQr: (id) => api.get(`${base}/${id}`),
    getStats: () => api.get(`${base}/stats`),
    createQr: (data) => api.post(base, data),
    updateQr: (id, data) => api.put(`${base}/${id}`, data),
    deleteQr: (id) => api.delete(`${base}/${id}`),
};