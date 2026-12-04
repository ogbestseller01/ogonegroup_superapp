// src/services/jobReassignment.service.js
import api from './api';

export const jobReassignmentService = {
    getAll:         (params) => api.get('/v4/admin/job-reassignments', { params }),
    getTechnicians: (jobId)  => api.get('/v4/admin/job-reassignments/technicians', { params: { job_id: jobId } }),
    getHistory:     (jobId)  => api.get(`/v4/admin/jobs/${jobId}/reassignments`),

    reassign: (jobId, { technicianId, description, files = [] }) => {
        const form = new FormData();
        form.append('technician_id', technicianId);
        form.append('description', description);
        files.forEach((file) => form.append('attachments[]', file));

        return api.post(`/v4/admin/jobs/${jobId}/reassign`, form, {
            headers: { 'Content-Type': 'multipart/form-data' },
        });
    },

    downloadAttachment: (id, index) =>
        api.get(`/v4/admin/job-reassignments/${id}/attachments/${index}`, { responseType: 'blob' }),
};
