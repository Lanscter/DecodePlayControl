/*
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

// 自由流转状态枚举
export enum FreeFlowState {
  IDLE = 0,          // 空闲状态
  DISCOVERING = 1,   // 设备发现中
  CONNECTING = 2,    // 连接中
  CONNECTED = 3,     // 已连接
  TRANSFERRING = 4,  // 数据传输中
  ERROR = 5          // 错误状态
}

// 设备状态枚举
export enum DeviceStatus {
  ONLINE = 'online',
  OFFLINE = 'offline',
  CONNECTING = 'connecting',
  CONNECTED = 'connected',
  ERROR = 'error'
}

// 设备类型枚举
export enum DeviceType {
  PHONE = 0,
  TABLET = 1,
  TV = 2,
  WATCH = 3,
  CAR = 4,
  IOT = 5
}

// 设备信息接口
export interface DeviceInfo {
  deviceId: string;
  deviceName: string;
  deviceType: DeviceType;
  networkId?: string;
  status: DeviceStatus;
  signalStrength?: number; // 信号强度 0-100
  lastSeen?: number; // 最后在线时间戳
  capabilities?: string[]; // 设备能力列表
}

// 播放状态数据接口（需要跨设备同步的数据）
export interface PlaybackStateData {
  videoIndex: number;           // 当前播放的视频索引
  currentTime: number;          // 当前播放时间（秒）
  playState: number;            // 播放状态（0: IDLE, 1: PLAYING, 2: PAUSE, 3: ENDED）
  playSpeed: number;            // 播放速度
  isLoopEnabled: boolean;       // 是否启用循环
  isLocked: boolean;            // 是否锁屏
  isNightMode: boolean;         // 是否夜间模式
  durationTime: number;         // 视频总时长（秒）
  videoSourceName?: string;     // 视频源名称（可选）
  timestamp: number;            // 时间戳
}

// 网络状态接口
export interface NetworkStatus {
  isAvailable: boolean;
  networkType: string;
  signalStrength: number;
}

// 简单网络状态接口
export interface SimpleNetworkStatus {
  isAvailable: boolean;
  networkType: string;
}

// 自由流转服务抽象接口
// 模拟实现和真实实现都必须实现此接口
export interface IFreeFlowService {
  // 初始化服务
  initialize(): Promise<void>;
  
  // 清理资源
  cleanup(): Promise<void>;
  
  // 设备发现相关
  startDeviceDiscovery(): Promise<void>;
  stopDeviceDiscovery(): Promise<void>;
  
  // 设备连接相关
  connectToDevice(deviceId: string): Promise<boolean>;
  startFlowToDevice(deviceId: string, stateData: PlaybackStateData): Promise<boolean>;
  
  // 播放状态同步
  savePlaybackState(stateData: PlaybackStateData): Promise<boolean>;
  loadPlaybackState(): Promise<PlaybackStateData | null>;
  clearPlaybackState(): Promise<boolean>;
  
  // 状态获取
  getCurrentState(): FreeFlowState;
  getDiscoveredDevices(): DeviceInfo[];
  getConnectedDevice(): DeviceInfo | null;
  
  // 网络状态检查（增强功能）
  checkNetworkStatus(): NetworkStatus;
  getNetworkStatus(): SimpleNetworkStatus;
  simulateNetworkChange(): void;
  
  // 回调注册
  onStateChange(callback: (state: FreeFlowState) => void): void;
  onDeviceListChange(callback: (devices: DeviceInfo[]) => void): void;
  offStateChange(callback: (state: FreeFlowState) => void): void;
  offDeviceListChange(callback: (devices: DeviceInfo[]) => void): void;
}