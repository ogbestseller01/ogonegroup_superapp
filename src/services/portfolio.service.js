// src/services/portfolio.service.js
import api from './api';

const toFormData = (data) => {
    if (data instanceof FormData) return data;
    const fd = new FormData();
    Object.entries(data || {}).forEach(([key, value]) => {
        if (value === undefined || value === null) return;
        if (Array.isArray(value)) {
            value.forEach((v) => fd.append(`${key}[]`, v));
        } else {
            fd.append(key, value);
        }
    });
    return fd;
};

export const portfolioService = {
    // ---------- PUBLIC (no auth — customer website) ----------
    getPublicPortfolios: (params) => api.get('/v1/portfolios', { params }),
    getPublicByTechnician: (technicianId) => api.get(`/v1/portfolios/${technicianId}`),

    // ---------- AUTHENTICATED (admin + technician) ----------
    getPortfolios: (params) => api.get('/v3/portfolios', { params }),
    getPortfoliosByTechnician: (technicianId) =>
        api.get(`/v3/portfolios/technician/${technicianId}`),
    getMyPortfolios: () => api.get('/v3/portfolios/my'),

    createPortfolio: (data) => api.post('/v3/portfolios', toFormData(data)),

    updatePortfolio: (id, data) => {
        const fd = toFormData(data);
        fd.append('_method', 'PUT');
        return api.post(`/v3/portfolios/${id}`, fd);
    },

    deletePortfolio: (id) => api.delete(`/v3/portfolios/${id}`),
    updateSocialLinks: (id, data) => api.put(`/v3/portfolios/${id}/social-links`, data),

    // Status Route
    updatePortfolioStatus: (id, status) => api.patch(`/v3/portfolios/${id}/status`, { status }),

    deletePortfolioAdmin: (id) => api.delete(`/v3/admin/portfolios/${id}`),
};