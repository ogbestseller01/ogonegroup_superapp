import { useAppDownloadQrs } from 'context/AppDownloadQrContext';

export const useAppDownloadQrManagement = () => {
    const { loading, error, create, update, delete: remove, clearError } = useAppDownloadQrs();

    return {
        loading,
        error,
        createQr: create,
        updateQr: update,
        deleteQr: remove,
        clearError,
    };
};