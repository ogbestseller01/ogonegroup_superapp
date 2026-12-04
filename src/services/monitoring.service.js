// src/services/monitoring.service.js
import api from './api';

export const monitoringService = {
    // ===== MAP & DASHBOARD =====
    getMap: (status, pendingDaysBack = 3) =>
        api.get('/v4/monitoring/map', {
            params: {
                status: status || undefined,
                pending_days_back: pendingDaysBack,
            },
        }),
    getNotifications: (days = 1) =>
        api.get('/v4/monitoring/notifications', { params: { days } }),
    getStatuses: () => api.get('/v4/monitoring/statuses'),
    getPendingHistory: (days = 3) =>
        api.get('/v4/monitoring/pending-history', { params: { days } }),

    // ===== TECHNICIANS =====
    getTechnicians: (params = {}) => api.get('/v4/monitoring/technicians', { params }),
    getTechnician: (id) => api.get(`/v4/monitoring/technicians/${id}`),
    getTechniciansByArea: (area) => api.get(`/v4/monitoring/technicians/area/${area}`),
    // renamed: endpoint now returns accepted requests (no 'completed' status in DB)
    getTechnicianAcceptedRequests: (id) =>
        api.get(`/v4/monitoring/technicians/${id}/accepted`),
    callTechnician: (technicianId, requestId) =>
        api.post(`/v4/monitoring/technicians/${technicianId}/call`, { request_id: requestId }),

    // ===== REQUESTS =====
    updateRequestStatus: (id, status, data = {}) =>
        api.patch(`/v4/monitoring/requests/${id}/status`, { status, ...data }),
    getRequestLogs: (id) => api.get(`/v4/monitoring/requests/${id}/logs`),
    getRequestTracking: (id) => api.get(`/v4/monitoring/requests/${id}/tracking`),
};

// ===== UTILITY FUNCTIONS =====
export const getWhatsAppUrl = (phone) => {
    if (!phone) return '#';
    const cleaned = phone.replace(/\D/g, '');
    const formatted = cleaned.length === 9 ? '255' + cleaned : cleaned;
    return `https://wa.me/${formatted}`;
};

export const getCallUrl = (phone) => {
    if (!phone) return '#';
    const cleaned = phone.replace(/\D/g, '');
    const formatted = cleaned.length === 9 ? '255' + cleaned : cleaned;
    return `tel:+${formatted}`;
};

export default monitoringService;