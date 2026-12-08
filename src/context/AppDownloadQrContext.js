import { createDataContext } from './createDataContext';
import { appDownloadQrService } from 'services/appDownloadQr.service';

const adapter = {
    getAll: (params) => appDownloadQrService.getQrs(params),
    getOne: (id) => appDownloadQrService.getQr(id),
    create: (data) => appDownloadQrService.createQr(data),
    update: (id, data) => appDownloadQrService.updateQr(id, data),
    delete: (id) => appDownloadQrService.deleteQr(id),
};

export const { Provider: AppDownloadQrProvider, useResource: useAppDownloadQrs } =
    createDataContext(adapter, 'AppDownloadQr');