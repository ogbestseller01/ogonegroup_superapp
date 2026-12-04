// src/services/technician.service.js
import api from './api';

export const technicianService = {
    // ===== PUBLIC =====
    getTechnicians:       (params) => api.get('/v1/technicians', { params }),
    getTechnician:        (id)     => api.get(`/v1/technicians/${id}`),
    getNearby:            (params) => api.get('/fundis/nearby', { params }),
    getNearbyByPlace:     (params) => api.get('/fundis/nearby-by-place', { params }),

    // ===== ADMIN — LISTS =====
    getAdminTechnicians:    (params) => api.get('/v20/admin/technicians',          { params }),
    getPendingTechnicians:  (params) => api.get('/v20/admin/technicians/pending',  { params }),
    getApprovedTechnicians: (params) => api.get('/v20/admin/technicians/approved', { params }),

    // ===== ADMIN — DETAILS =====
    // technician + user + services + payout account + service/location change requests
    getTechnicianOverview:   (id) => api.get(`/v20/admin/technicians/${id}/overview`),
    getTechnicianBiometrics: (id) => api.get(`/v20/admin/technicians/${id}/biometrics`),

    // ===== ADMIN — APPROVE TECHNICIAN =====
    approveTechnician: (id) => api.post(`/v19/admin/technicians/${id}/approve`),

    // ===== ADMIN — SERVICE CHANGE REQUESTS =====
    approveServiceChange: (id) =>
        api.post(`/v20/admin/service-changes/${id}/approve`),
    rejectServiceChange: (id, rejection_reason) =>
        api.post(`/v20/admin/service-changes/${id}/reject`, { rejection_reason }),

    // ===== ADMIN — LOCATION CHANGE REQUESTS =====
    approveLocationChange: (id) =>
        api.post(`/v20/admin/location-changes/${id}/approve`),
    rejectLocationChange: (id, rejection_reason) =>
        api.post(`/v20/admin/location-changes/${id}/reject`, { rejection_reason }),
    unblockLocationChange: (id) =>
        api.post(`/v20/admin/location-changes/${id}/unblock`),
};