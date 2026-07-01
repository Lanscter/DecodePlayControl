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

import { hilog } from '@kit.PerformanceAnalysisKit';
import { IFreeFlowService, FreeFlowState, DeviceStatus, DeviceType, DeviceInfo, PlaybackStateData, NetworkStatus, SimpleNetworkStatus } from './IFreeFlowService';

const DOMAIN = 0x0000;
const TAG = 'MockFreeFlowService';

// 从接口文件重新导出类型，保持向后兼容
export { FreeFlowState, DeviceStatus, DeviceType, DeviceInfo, PlaybackStateData } from './IFreeFlowService';

// 模拟设备数据 - 增强版
const MOCK_DEVICES: DeviceInfo[] = [
  {
    deviceId: 'device_001',
    deviceName: '华为手机',
    deviceType: DeviceType.PHONE,
    networkId: 'network_001',
    status: DeviceStatus.ONLINE,
    signalStrength: 85,
    lastSeen: Date.now(),
    capabilities: ['video_playback', 'audio_output', 'touch_input']
  },
  {
    deviceId: 'device_002',
    deviceName: '华为平板',
    deviceType: DeviceType.TABLET,
    networkId: 'network_002',
    status: DeviceStatus.ONLINE,
    signalStrength: 92,
    lastSeen: Date.now(),
    capabilities: ['video_playback', 'audio_output', 'touch_input', 'large_screen']
  },
  {
    deviceId: 'device_003',
    deviceName: '华为智慧屏',
    deviceType: DeviceType.TV,
    networkId: 'network_003',
    status: DeviceStatus.ONLINE,
    signalStrength: 78,
    lastSeen: Date.now(),
    capabilities: ['video_playback', 'audio_output', 'remote_control', 'large_screen', 'hdr_support']
  },
  {
    deviceId: 'device_004',
    deviceName: '华为手表',
    deviceType: DeviceType.WATCH,
    networkId: 'network_004',
    status: DeviceStatus.OFFLINE,
    signalStrength: 0,
    lastSeen: Date.now() - 3600000, // 1小时前
    capabilities: ['audio_output', 'notification']
  },
  {
    deviceId: 'device_005',
    deviceName: '华为车机',
    deviceType: DeviceType.CAR,
    networkId: 'network_005',
    status: DeviceStatus.ONLINE,
    signalStrength: 65,
    lastSeen: Date.now(),
    capabilities: ['video_playback', 'audio_output', 'vehicle_integration']
  }
];

export class MockFreeFlowService implements IFreeFlowService {
  private static instance: MockFreeFlowService | null = null;
  
  // 当前状态
  private currentState: FreeFlowState = FreeFlowState.IDLE;
  
  // 发现的设备列表
  private discoveredDevices: DeviceInfo[] = [];
  
  // 当前连接的设备
  private connectedDevice: DeviceInfo | null = null;
  
  // 状态变化回调
  private stateChangeCallbacks: ((state: FreeFlowState) => void)[] = [];
  private deviceListChangeCallbacks: ((devices: DeviceInfo[]) => void)[] = [];
  
  // 模拟分布式数据存储
  private mockStorage: Map<string, string> = new Map();
  
  // 网络状态管理
  private isNetworkAvailable: boolean = true;
  private networkType: string = 'wifi';
  private discoveryTimer: number | null = null;
  private deviceStatusTimer: number | null = null;
  
  private constructor() {
    // 私有构造函数，确保单例模式
  }
  
  public static getInstance(): MockFreeFlowService {
    if (!MockFreeFlowService.instance) {
      MockFreeFlowService.instance = new MockFreeFlowService();
    }
    return MockFreeFlowService.instance;
  }
  
  // 初始化服务
  public async initialize(): Promise<void> {
    try {
      hilog.info(DOMAIN, TAG, '初始化自由流转服务（模拟模式）');
      
      // 模拟初始化过程
      await new Promise<void>(resolve => setTimeout(resolve, 500));
      
      this.setState(FreeFlowState.IDLE);
      hilog.info(DOMAIN, TAG, '自由流转服务初始化完成（模拟模式）');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `自由流转服务初始化失败: ${JSON.stringify(error)}`);
      this.setState(FreeFlowState.ERROR);
    }
  }
  
  // 开始设备发现（增强模拟）
  public async startDeviceDiscovery(): Promise<void> {
    try {
      // 停止之前的发现过程
      this.stopDeviceDiscovery();
      
      this.discoveredDevices = [];
      this.setState(FreeFlowState.DISCOVERING);
      
      hilog.info(DOMAIN, TAG, '开始设备发现（增强模拟）');
      
      // 检查网络状态
      if (!this.isNetworkAvailable) {
        hilog.warn(DOMAIN, TAG, '网络不可用，无法发现设备');
        this.setState(FreeFlowState.ERROR);
        return;
      }
      
      // 模拟网络扫描过程
      this.discoveryTimer = setInterval(() => {
        this.simulateDeviceDiscovery();
      }, 1000);
      
      // 模拟设备状态更新
      this.deviceStatusTimer = setInterval(() => {
        this.updateDeviceStatus();
      }, 3000);
      
      // 首次发现设备
      setTimeout(() => {
        this.simulateDeviceDiscovery();
      }, 500);
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `开始设备发现失败: ${JSON.stringify(error)}`);
      this.setState(FreeFlowState.ERROR);
    }
  }
  
  // 模拟设备发现过程
  private simulateDeviceDiscovery(): void {
    try {
      // 随机决定是否发现新设备
      const shouldDiscoverNewDevice = Math.random() > 0.3;
      
      if (shouldDiscoverNewDevice) {
        // 从模拟设备池中随机选择设备
        const availableDevices = MOCK_DEVICES.filter(device => 
          device.status === DeviceStatus.ONLINE || device.status === DeviceStatus.OFFLINE
        );
        
        if (availableDevices.length > 0) {
          const randomIndex = Math.floor(Math.random() * availableDevices.length);
          const sourceDevice = availableDevices[randomIndex];
          const device: DeviceInfo = {
            deviceId: sourceDevice.deviceId,
            deviceName: sourceDevice.deviceName,
            deviceType: sourceDevice.deviceType,
            networkId: sourceDevice.networkId,
            status: sourceDevice.status,
            signalStrength: sourceDevice.signalStrength,
            lastSeen: sourceDevice.lastSeen,
            capabilities: sourceDevice.capabilities ? [...sourceDevice.capabilities] : undefined
          };
          
          // 更新设备状态（模拟信号强度变化）
          device.signalStrength = Math.floor(Math.random() * 30) + 70; // 70-100之间的信号强度
          device.lastSeen = Date.now();
          
          // 检查设备是否已经在发现列表中
          const existingIndex = this.discoveredDevices.findIndex(d => d.deviceId === device.deviceId);
          
          if (existingIndex === -1) {
            // 新设备，添加到列表
            this.discoveredDevices.push(device);
            hilog.info(DOMAIN, TAG, `发现新设备: ${device.deviceName} (信号强度: ${device.signalStrength}%)`);
          } else {
            // 更新现有设备状态
            this.discoveredDevices[existingIndex] = device;
          }
          
          this.notifyDeviceListChanged();
        }
      }
      
      // 随机移除一些设备（模拟设备离开网络）
      if (this.discoveredDevices.length > 0 && Math.random() > 0.8) {
        const removeIndex = Math.floor(Math.random() * this.discoveredDevices.length);
        const removedDevice = this.discoveredDevices[removeIndex];
        this.discoveredDevices.splice(removeIndex, 1);
        hilog.info(DOMAIN, TAG, `设备离开网络: ${removedDevice.deviceName}`);
        this.notifyDeviceListChanged();
      }
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `模拟设备发现过程失败: ${JSON.stringify(error)}`);
    }
  }
  
  // 更新设备状态
  private updateDeviceStatus(): void {
    try {
      let changed = false;
      
      this.discoveredDevices.forEach(device => {
        // 随机更新设备状态
        if (Math.random() > 0.7) {
          const oldSignalStrength = device.signalStrength || 0;
          const newSignalStrength = Math.max(30, Math.min(100, oldSignalStrength + (Math.random() * 20 - 10)));
          
          if (Math.abs(newSignalStrength - oldSignalStrength) > 5) {
            device.signalStrength = newSignalStrength;
            device.lastSeen = Date.now();
            changed = true;
          }
        }
        
        // 随机切换在线/离线状态
        if (Math.random() > 0.9) {
          const newStatus = device.status === DeviceStatus.ONLINE ? DeviceStatus.OFFLINE : DeviceStatus.ONLINE;
          if (device.status !== newStatus) {
            device.status = newStatus;
            device.signalStrength = newStatus === DeviceStatus.ONLINE ? 
              Math.floor(Math.random() * 30) + 70 : 0;
            changed = true;
            hilog.info(DOMAIN, TAG, `设备状态变化: ${device.deviceName} -> ${newStatus}`);
          }
        }
      });
      
      if (changed) {
        this.notifyDeviceListChanged();
      }
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `更新设备状态失败: ${JSON.stringify(error)}`);
    }
  }
  
  // 停止设备发现
  public async stopDeviceDiscovery(): Promise<void> {
    try {
      hilog.info(DOMAIN, TAG, '停止设备发现（增强模拟）');
      
      // 清理定时器
      if (this.discoveryTimer !== null) {
        clearInterval(this.discoveryTimer);
        this.discoveryTimer = null;
      }
      
      if (this.deviceStatusTimer !== null) {
        clearInterval(this.deviceStatusTimer);
        this.deviceStatusTimer = null;
      }
      
      if (this.currentState === FreeFlowState.DISCOVERING) {
        this.setState(FreeFlowState.IDLE);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, `停止设备发现失败: ${JSON.stringify(error)}`);
    }
  }
  
  // 连接到设备（增强模拟）
  public async connectToDevice(deviceId: string): Promise<boolean> {
    const device = this.discoveredDevices.find(d => d.deviceId === deviceId);
    if (!device) {
      hilog.error(DOMAIN, TAG, `设备未找到: ${deviceId}`);
      return false;
    }
    
    // 检查设备状态
    if (device.status !== DeviceStatus.ONLINE) {
      hilog.error(DOMAIN, TAG, `设备不在线: ${device.deviceName} (状态: ${device.status})`);
      return false;
    }
    
    // 检查信号强度
    if ((device.signalStrength || 0) < 50) {
      hilog.warn(DOMAIN, TAG, `设备信号弱: ${device.deviceName} (信号强度: ${device.signalStrength}%)`);
    }
    
    try {
      this.setState(FreeFlowState.CONNECTING);
      this.connectedDevice = device;
      
      // 更新设备状态为连接中
      device.status = DeviceStatus.CONNECTING;
      this.notifyDeviceListChanged();
      
      hilog.info(DOMAIN, TAG, `开始连接到设备: ${device.deviceName} (信号强度: ${device.signalStrength}%)`);
      
      // 模拟连接过程，根据信号强度决定连接时间
      const connectionTime = 1000 + Math.max(0, 100 - (device.signalStrength || 0)) * 20; // 1-3秒
      await new Promise<void>(resolve => setTimeout(resolve, connectionTime));
      
      // 模拟连接成功或失败
      const connectionSuccessRate = (device.signalStrength || 0) / 100;
      const isSuccess = Math.random() < connectionSuccessRate;
      
      if (isSuccess) {
        device.status = DeviceStatus.CONNECTED;
        this.setState(FreeFlowState.CONNECTED);
        hilog.info(DOMAIN, TAG, `成功连接到设备: ${device.deviceName} (连接时间: ${connectionTime}ms)`);
        
        // 停止设备发现
        await this.stopDeviceDiscovery();
        
        return true;
      } else {
        device.status = DeviceStatus.ONLINE;
        this.connectedDevice = null;
        this.setState(FreeFlowState.ERROR);
        hilog.error(DOMAIN, TAG, `连接设备失败: ${device.deviceName} (信号不稳定)`);
        return false;
      }
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `连接设备异常: ${JSON.stringify(error)}`);
      if (device) {
        device.status = DeviceStatus.ONLINE;
      }
      this.setState(FreeFlowState.ERROR);
      this.connectedDevice = null;
      return false;
    }
  }
  
  // 保存播放状态到模拟存储
  public async savePlaybackState(stateData: PlaybackStateData): Promise<boolean> {
    try {
      // 添加时间戳
      stateData.timestamp = Date.now();
      
      // 保存到模拟存储
      this.mockStorage.set('playback_state', JSON.stringify(stateData));
      
      hilog.info(DOMAIN, TAG, `播放状态已保存（模拟）: ${JSON.stringify(stateData)}`);
      return true;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `保存播放状态失败: ${JSON.stringify(error)}`);
      return false;
    }
  }
  
  // 从模拟存储加载播放状态
  public async loadPlaybackState(): Promise<PlaybackStateData | null> {
    try {
      const value = this.mockStorage.get('playback_state');
      if (!value) {
        hilog.info(DOMAIN, TAG, '模拟存储中没有播放状态数据');
        return null;
      }
      
      const stateData: PlaybackStateData = JSON.parse(value);
      hilog.info(DOMAIN, TAG, `播放状态已加载（模拟）: ${JSON.stringify(stateData)}`);
      
      return stateData;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `加载播放状态失败: ${JSON.stringify(error)}`);
      return null;
    }
  }
  
  // 清除模拟存储中的播放状态
  public async clearPlaybackState(): Promise<boolean> {
    try {
      this.mockStorage.delete('playback_state');
      hilog.info(DOMAIN, TAG, '播放状态已清除（模拟）');
      return true;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `清除播放状态失败: ${JSON.stringify(error)}`);
      return false;
    }
  }
  
  // 开始流转到目标设备（模拟）
  public async startFlowToDevice(deviceId: string, stateData: PlaybackStateData): Promise<boolean> {
    try {
      this.setState(FreeFlowState.TRANSFERRING);
      
      // 1. 保存播放状态到模拟存储
      const saved = await this.savePlaybackState(stateData);
      if (!saved) {
        hilog.error(DOMAIN, TAG, '保存播放状态失败，流转中止');
        this.setState(FreeFlowState.ERROR);
        return false;
      }
      
      // 2. 连接到目标设备
      const connected = await this.connectToDevice(deviceId);
      if (!connected) {
        hilog.error(DOMAIN, TAG, '连接设备失败，流转中止');
        this.setState(FreeFlowState.ERROR);
        return false;
      }
      
      // 3. 模拟流转过程
      await new Promise<void>(resolve => setTimeout(resolve, 2000));
      
      hilog.info(DOMAIN, TAG, '流转任务已启动（模拟），等待目标设备接收');
      
      // 模拟流转成功
      this.setState(FreeFlowState.IDLE);
      return true;
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `流转过程失败: ${JSON.stringify(error)}`);
      this.setState(FreeFlowState.ERROR);
      return false;
    }
  }
  
  // 获取当前状态
  public getCurrentState(): FreeFlowState {
    return this.currentState;
  }
  
  // 获取发现的设备列表
  public getDiscoveredDevices(): DeviceInfo[] {
    return [...this.discoveredDevices];
  }
  
  // 获取当前连接的设备
  public getConnectedDevice(): DeviceInfo | null {
    return this.connectedDevice;
  }
  
  // 注册状态变化回调
  public onStateChange(callback: (state: FreeFlowState) => void): void {
    this.stateChangeCallbacks.push(callback);
  }
  
  // 注册设备列表变化回调
  public onDeviceListChange(callback: (devices: DeviceInfo[]) => void): void {
    this.deviceListChangeCallbacks.push(callback);
  }
  
  // 移除状态变化回调
  public offStateChange(callback: (state: FreeFlowState) => void): void {
    const index = this.stateChangeCallbacks.indexOf(callback);
    if (index !== -1) {
      this.stateChangeCallbacks.splice(index, 1);
    }
  }
  
  // 移除设备列表变化回调
  public offDeviceListChange(callback: (devices: DeviceInfo[]) => void): void {
    const index = this.deviceListChangeCallbacks.indexOf(callback);
    if (index !== -1) {
      this.deviceListChangeCallbacks.splice(index, 1);
    }
  }
  
  // 设置状态并通知回调
  private setState(state: FreeFlowState): void {
    this.currentState = state;
    hilog.info(DOMAIN, TAG, `自由流转状态更新: ${FreeFlowState[state]}`);
    
    // 通知所有状态变化回调
    this.stateChangeCallbacks.forEach(callback => {
      try {
        callback(state);
      } catch (error) {
        hilog.error(DOMAIN, TAG, `状态变化回调执行失败: ${JSON.stringify(error)}`);
      }
    });
  }
  
  // 通知设备列表变化
  private notifyDeviceListChanged(): void {
    const devices = this.getDiscoveredDevices();
    hilog.info(DOMAIN, TAG, `设备列表更新，当前设备数: ${devices.length}`);
    
    // 通知所有设备列表变化回调
    this.deviceListChangeCallbacks.forEach(callback => {
      try {
        callback(devices);
      } catch (error) {
        hilog.error(DOMAIN, TAG, `设备列表变化回调执行失败: ${JSON.stringify(error)}`);
      }
    });
  }
  
  // 检查网络状态
  public checkNetworkStatus(): NetworkStatus {
    // 模拟网络状态检查
    const isAvailable = Math.random() > 0.1; // 90%的概率网络可用
    const networkTypes = ['wifi', 'cellular', 'ethernet', 'unknown'];
    const networkType = networkTypes[Math.floor(Math.random() * networkTypes.length)];
    const signalStrength = isAvailable ? Math.floor(Math.random() * 50) + 50 : 0; // 50-100%信号强度
    
    this.isNetworkAvailable = isAvailable;
    this.networkType = networkType;
    
    return {
      isAvailable,
      networkType,
      signalStrength
    };
  }

  // 模拟网络状态变化
  public simulateNetworkChange(): void {
    const oldStatus = this.isNetworkAvailable;
    const newStatus = Math.random() > 0.2; // 80%的概率保持原状态
    
    if (oldStatus !== newStatus) {
      this.isNetworkAvailable = newStatus;
      const networkTypes = ['wifi', 'cellular', 'ethernet', 'unknown'];
      this.networkType = networkTypes[Math.floor(Math.random() * networkTypes.length)];
      
      hilog.info(DOMAIN, TAG, `网络状态变化: ${oldStatus ? '可用' : '不可用'} -> ${newStatus ? '可用' : '不可用'} (类型: ${this.networkType})`);
      
      // 如果网络不可用，清空设备列表
      if (!newStatus) {
        this.discoveredDevices = [];
        this.notifyDeviceListChanged();
      }
    }
  }

  // 获取当前网络状态
  public getNetworkStatus(): SimpleNetworkStatus {
    return {
      isAvailable: this.isNetworkAvailable,
      networkType: this.networkType
    };
  }

  // 清理资源
  public async cleanup(): Promise<void> {
    try {
      // 停止设备发现
      await this.stopDeviceDiscovery();
      
      // 清空设备列表
      this.discoveredDevices = [];
      this.connectedDevice = null;
      
      // 清空回调
      this.stateChangeCallbacks = [];
      this.deviceListChangeCallbacks = [];
      
      this.setState(FreeFlowState.IDLE);
      hilog.info(DOMAIN, TAG, '自由流转服务资源已清理（模拟）');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `清理资源失败: ${JSON.stringify(error)}`);
    }
  }
}

// 向后兼容：导出原来的FreeFlowService名称
export { MockFreeFlowService as FreeFlowService };