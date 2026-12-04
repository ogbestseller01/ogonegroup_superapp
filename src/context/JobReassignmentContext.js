// src/context/JobReassignmentContext.js
import { createDataContext } from './createDataContext';
import { jobReassignmentService } from 'services/jobReassignment.service';

const adapter = {
    getAll: (params)      => jobReassignmentService.getAll(params),
    getOne: (jobId)       => jobReassignmentService.getHistory(jobId),
    create: (payload)     => jobReassignmentService.reassign(payload?.jobId, payload),
    update: (_id, _data)  => Promise.resolve({ data: null }),
    delete: (_id)         => Promise.resolve({ data: null }),
};

export const { Provider: JobReassignmentProvider, useResource: useJobReassignments } =
    createDataContext(adapter, 'JobReassignment');
