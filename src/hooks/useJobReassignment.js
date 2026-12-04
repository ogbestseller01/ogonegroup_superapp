// src/hooks/useJobReassignment.js
import { useCallback } from 'react';
import { useJobReassignments } from 'context/JobReassignmentContext';
import { jobReassignmentService } from 'services/jobReassignment.service';

export const useJobReassignment = () => {
    const { items, loading, error, fetchAll, clearError } = useJobReassignments();

    const getReassignments = useCallback((params) => fetchAll(params), [fetchAll]);

    const getTechnicians = useCallback(async (jobId) => {
        const res = await jobReassignmentService.getTechnicians(jobId);
        return res?.data?.data ?? [];
    }, []);

    const getHistory = useCallback(async (jobId) => {
        const res = await jobReassignmentService.getHistory(jobId);
        return res?.data?.data ?? null;
    }, []);

    const reassign = useCallback(async (jobId, payload) => {
        const res = await jobReassignmentService.reassign(jobId, payload);
        return res?.data;
    }, []);

    const downloadAttachment = useCallback(async (id, file) => {
        const res = await jobReassignmentService.downloadAttachment(id, file.index);
        const url = window.URL.createObjectURL(res.data);
        const link = document.createElement('a');
        link.href = url;
        link.download = file.name;
        document.body.appendChild(link);
        link.click();
        link.remove();
        window.URL.revokeObjectURL(url);
    }, []);

    return {
        reassignments: items,
        loading,
        error,
        clearError,
        getReassignments,
        getTechnicians,
        getHistory,
        reassign,
        downloadAttachment,
    };
};
