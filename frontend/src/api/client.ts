import axios from 'axios';

const client = axios.create({ withCredentials: true });

export type HAState = {
  entity_id: string;
  state: string;
  attributes: Record<string, unknown>;
  last_changed: string;
  last_updated: string;
};

export type HistoryPoint = { t: number; v: number };

export type WebcamCamera = { id: string; name: string; type: 'hls' | 'mjpeg' | 'youtube'; url: string };

export type TimelapseWindow = { hours: 3 | 6 | 12 | 24; available: boolean; updatedAt: string | null };

export const api = {
  login: (username: string, password: string) =>
    client.post('/api/auth/login', { username, password }),

  logout: () => client.post('/api/auth/logout'),

  me: () => client.get<{ username: string }>('/api/auth/me'),

  states: (ids: string) =>
    client.get<Record<string, HAState>>(`/api/weather/states?ids=${ids}`),

  history: (entityId: string, hours: number) =>
    client.get<HistoryPoint[]>(`/api/weather/history/${entityId}?hours=${hours}`),

  webcam: () => client.get<WebcamCamera[]>('/api/weather/webcam'),

  timelapse: () => client.get<TimelapseWindow[]>('/api/weather/timelapse'),

};
