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
import { window } from '@kit.ArkUI';
import { resourceManager } from '@kit.LocalizationKit';
import { PlayerState } from '../model/PlayerStateModel';
import { CommonConstants as Const } from '../common/CommonConstants';
import player from 'libplayer.so';
import { FreeFlowServiceFactory, FreeFlowState, PlaybackStateData, DeviceInfo } from './FreeFlowServiceFactory';
import type { IFreeFlowService } from './IFreeFlowService';

const DOMAIN = 0x0000;
const TAG = 'VideoPlayViewModel';

@Observed
export class VideoPlayViewModel {
  @Track chooseNumber: number = -1;
  @Track chooseSpeed: number = Const.VIDEO_DEFAULT_SPEED;
  @Track isUse: boolean = false;
  @Track isSpeedListVisible: boolean = false;
  @Track isSwitchEnable: boolean = true;
  @Track currentTime: number = 0;
  @Track durationTime: number = 0;
  @Track speedText: string | Resource = $r('app.string.Default_speed_text');
  @Track isSeek: boolean = false;
  @Track playState: PlayerState = PlayerState.IDLE;
  @Track isLoopEnabled: boolean = false;  // 循环播放开关
  @Track isLocked: boolean = false;  // 锁屏状态开关
  @Track isNightMode: boolean = false;  // 夜间模式开关
  @Track freeFlowState: FreeFlowState = FreeFlowState.IDLE;  // 自由流转状态
  @Track isDeviceListVisible: boolean = false;  // 设备列表是否显示
  @Track discoveredDevices: DeviceInfo[] = [];  // 发现的设备列表
  @Track connectedDevice: DeviceInfo | null = null;  // 当前连接的设备

  public videoSources: resourceManager.RawFileDescriptor[] = [];
  private freeFlowService: IFreeFlowService = FreeFlowServiceFactory.getInstance();
  public nativePlayerObj: bigint = BigInt(0);
  
  private timerId: number = -1;
  private hostContext: Context | undefined = undefined;

  setUIContext(uiContext: UIContext): void {
    this.hostContext = uiContext.getHostContext();
  }

  async initialize(): Promise<void> {
    try {
      await this.setWindowProperties();
      this.registerEventListeners();
      this.startTimer();
      await this.initializeFreeFlowService();
    } catch (error) {
      hilog.error(DOMAIN, TAG, `initialize catch error, code: ${error.code}, message: ${error.message}`);
    }
  }

  async setWindowProperties(): Promise<void> {
    if (!this.hostContext) {
      return;
    }
    
    try {
      const topWindow = await window.getLastWindow(this.hostContext);
      await topWindow.setWindowSystemBarProperties({
        statusBarContentColor: this.isNightMode ? '#A0A0A0' : '#FFFFFF'
      });
      
      await topWindow.setWindowKeepScreenOn(true);
    } catch (error) {
      hilog.error(DOMAIN, TAG, `Failed to set window properties. Cause: ${error.code}, message: ${error.message}`);
    }
  }

  registerEventListeners(): void {
    if (!this.hostContext) {
      return;
    }
    
    this.hostContext.eventHub.on('onBackground', () => this.onBackground());
    this.hostContext.eventHub.on('onForeground', () => this.onForeground());
  }

  unregisterEventListeners(): void {
    if (!this.hostContext) {
      return;
    }
    
    this.hostContext.eventHub.off('onBackground');
    this.hostContext.eventHub.off('onForeground');
  }

  startTimer(): void {
    this.stopTimer();
    this.timerId = setInterval(() => {
      if (this.nativePlayerObj === BigInt(0)) {
        return;
      }
      if (!this.isSeek) {
        try {
          const renderTime = player.getRenderTime(this.nativePlayerObj);
          this.currentTime = renderTime / Const.TIME_RATIO;
          
          // 检测播放是否结束
          if (this.durationTime > 0 && this.currentTime >= this.durationTime) {
            this.handlePlaybackEnded();
          }
        } catch (error) {
          hilog.error(DOMAIN, TAG, `getRenderTime failed: ${error.code}, message: ${error.message}`);
        }
      }
    }, Const.TIME_INTERVAL);
  }

  stopTimer(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  onBackground(): void {
    if (this.nativePlayerObj !== BigInt(0)) {
      player.pause(this.nativePlayerObj);
    }
  }

  onForeground(): void {
    if (this.playState === PlayerState.PLAYING) {
      if (this.nativePlayerObj !== BigInt(0)) {
        player.resume(this.nativePlayerObj);
      }
    }
  }

  togglePlayPause(playState: PlayerState): PlayerState {
    if (this.nativePlayerObj === BigInt(0)) {
      return playState;
    }
    
    if (playState === PlayerState.PLAYING) {
      player.pause(this.nativePlayerObj);
      return PlayerState.PAUSE;
    } else if (playState === PlayerState.PAUSE) {
      player.resume(this.nativePlayerObj);
      return PlayerState.PLAYING;
    }
    return playState;
  }

  // 处理播放结束
  handlePlaybackEnded(): void {
    this.playState = PlayerState.ENDED;
    
    if (this.isLoopEnabled) {
      // 循环播放：重新开始
      setTimeout(() => {
        this.seekToStart();
        this.playState = PlayerState.PLAYING;
        if (this.nativePlayerObj !== BigInt(0)) {
          player.resume(this.nativePlayerObj);
        }
      }, 500); // 延迟500ms后重新开始
    }
  }

  // 跳转到视频开头
  async seekToStart(): Promise<void> {
    if (this.nativePlayerObj === BigInt(0)) {
      return;
    }
    try {
      await player.seekVideo(this.nativePlayerObj, 0);
      this.currentTime = 0;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `Seek to start failed: ${error.code}, message: ${error.message}`);
    }
  }

  // 切换循环播放模式
  toggleLoopMode(): void {
    this.isLoopEnabled = !this.isLoopEnabled;
  }

  // 切换锁屏模式
  toggleLockMode(): void {
    this.isLocked = !this.isLocked;
  }

  // 切换夜间模式
  toggleNightMode(): void {
    this.isNightMode = !this.isNightMode;
    // 更新状态栏颜色
    this.setWindowProperties();
  }

  onSliderChange(value: number, mode: SliderChangeMode): void {
    this.currentTime = value;
    
    if (this.durationTime > 0) {
      if (mode === SliderChangeMode.Begin) {
        this.isSeek = true;
      }
      
      if (mode === SliderChangeMode.End) {
        this.performSeek(value);
      }
    }
  }

  async performSeek(value: number): Promise<void> {
    if (this.nativePlayerObj === BigInt(0)) {
      return;
    }
    
    try {
      await player.seekVideo(this.nativePlayerObj, value);
      setTimeout(() => {
        this.isSeek = false;
      }, Const.RELOAD_TIME);
    } catch (error) {
      hilog.error(DOMAIN, TAG, `Seek failed: ${error.code}, message: ${error.message}`);
    }
  }

  toggleSpeedList(): void {
    // 锁屏状态下不显示速度列表
    if (!this.isLocked) {
      this.isSpeedListVisible = true;
    }
  }

  hideSpeedList(): void {
    if (this.isSpeedListVisible) {
      this.isSpeedListVisible = false;
    }
  }

  onSpeedSelected(speed: number, index: number): void {
    if (this.chooseSpeed !== speed) {
      this.chooseSpeed = speed;
      if (this.nativePlayerObj !== BigInt(0)) {
        player.setSpeed(this.nativePlayerObj, speed);
      }
      this.speedText = Const.VIDEO_SPEED_TEXT_ARR[index];
      this.isSpeedListVisible = false;
    }
  }

  async onVideoSelected(index: number, rawDes: resourceManager.RawFileDescriptor): Promise<PlayerState | null> {
    if (this.chooseNumber === index) {
      return null;
    }
    
    this.isSwitchEnable = false;
    this.durationTime = 0;
    this.chooseNumber = index;
    this.isUse = false;
    this.chooseSpeed = Const.VIDEO_DEFAULT_SPEED;
    this.speedText = $r('app.string.Default_speed_text');
    
    if (!rawDes) {
      hilog.error(DOMAIN, TAG, 'player inputFile is null');
      this.isSwitchEnable = true;
      return null;
    }
    
    try {
      await this.releasePlayer();
      this.nativePlayerObj = player.createPlayer();
      const data = await player.init(this.nativePlayerObj, rawDes.fd, rawDes.offset, rawDes.length);
      this.isSeek = false;
      
      if (data.code === 0) {
        this.durationTime = data.durationTime / Const.TIME_RATIO;
        this.isUse = true;
        this.isSwitchEnable = true;
        
        player.play(this.nativePlayerObj);
        return PlayerState.PLAYING;
      } else {
        hilog.error(DOMAIN, TAG, 'player init failed, err code is ' + data.code);
        await this.releasePlayer();
      }
      
      this.isSwitchEnable = true;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `Switch video failed: ${error.code}, message: ${error.message}`);
      await this.releasePlayer();
      this.isSwitchEnable = true;
    }
    
    return null;
  }

  async releasePlayer(): Promise<void> {
    if (this.nativePlayerObj !== BigInt(0)) {
      try {
        player.releasePlayer(this.nativePlayerObj);
        this.nativePlayerObj = BigInt(0);
      } catch (error) {
        hilog.error(DOMAIN, TAG, `Release player failed: ${error.code}, message: ${error.message}`);
      }
    }
  }

  // 自由流转相关方法
  private async initializeFreeFlowService(): Promise<void> {
    try {
      await this.freeFlowService.initialize();
      
      // 注册状态变化回调
      this.freeFlowService.onStateChange((state: FreeFlowState) => {
        this.freeFlowState = state;
        // 更新连接的设备信息
        this.connectedDevice = this.freeFlowService.getConnectedDevice();
        hilog.info(DOMAIN, TAG, `自由流转状态变化: ${FreeFlowState[state]}, 连接设备: ${this.connectedDevice?.deviceName || '无'}`);
      });
      
      // 注册设备列表变化回调
      this.freeFlowService.onDeviceListChange((devices: DeviceInfo[]) => {
        this.discoveredDevices = devices;
        hilog.info(DOMAIN, TAG, `设备列表更新，设备数量: ${devices.length}`);
      });
      
      hilog.info(DOMAIN, TAG, '自由流转服务初始化完成');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `自由流转服务初始化失败: ${JSON.stringify(error)}`);
    }
  }

  private async cleanupFreeFlowService(): Promise<void> {
    try {
      await this.freeFlowService.cleanup();
      this.connectedDevice = null;
      hilog.info(DOMAIN, TAG, '自由流转服务清理完成');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `自由流转服务清理失败: ${JSON.stringify(error)}`);
    }
  }

  // 开始设备发现
  async startDeviceDiscovery(): Promise<void> {
    try {
      this.isDeviceListVisible = true;
      await this.freeFlowService.startDeviceDiscovery();
      hilog.info(DOMAIN, TAG, '开始设备发现');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `开始设备发现失败: ${JSON.stringify(error)}`);
      this.isDeviceListVisible = false;
    }
  }

  // 停止设备发现
  async stopDeviceDiscovery(): Promise<void> {
    try {
      await this.freeFlowService.stopDeviceDiscovery();
      this.isDeviceListVisible = false;
      hilog.info(DOMAIN, TAG, '停止设备发现');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `停止设备发现失败: ${JSON.stringify(error)}`);
    }
  }

  // 连接到设备并开始流转
  async startFlowToDevice(deviceId: string): Promise<boolean> {
    try {
      // 准备播放状态数据
      const playbackState: PlaybackStateData = {
        videoIndex: this.chooseNumber,
        currentTime: this.currentTime,
        playState: this.playState,
        playSpeed: this.chooseSpeed,
        isLoopEnabled: this.isLoopEnabled,
        isLocked: this.isLocked,
        isNightMode: this.isNightMode,
        durationTime: this.durationTime,
        videoSourceName: this.videoSources[this.chooseNumber] ? `video_${this.chooseNumber}` : undefined,
        timestamp: Date.now()
      };
      
      // 开始流转
      const success = await this.freeFlowService.startFlowToDevice(deviceId, playbackState);
      
      if (success) {
        hilog.info(DOMAIN, TAG, `开始流转到设备: ${deviceId}`);
        // 流转成功后隐藏设备列表
        this.isDeviceListVisible = false;
      } else {
        hilog.error(DOMAIN, TAG, `流转到设备失败: ${deviceId}`);
      }
      
      return success;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `流转过程异常: ${JSON.stringify(error)}`);
      return false;
    }
  }

  // 从分布式存储加载播放状态
  async loadPlaybackStateFromStorage(): Promise<PlaybackStateData | null> {
    try {
      const stateData = await this.freeFlowService.loadPlaybackState();
      return stateData;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `加载播放状态失败: ${JSON.stringify(error)}`);
      return null;
    }
  }

  // 应用播放状态数据
  applyPlaybackState(stateData: PlaybackStateData): void {
    try {
      hilog.info(DOMAIN, TAG, `应用播放状态数据: ${JSON.stringify(stateData)}`);
      
      // 更新视图模型状态
      this.chooseNumber = stateData.videoIndex;
      this.currentTime = stateData.currentTime;
      this.playState = stateData.playState;
      this.chooseSpeed = stateData.playSpeed;
      this.isLoopEnabled = stateData.isLoopEnabled;
      this.isLocked = stateData.isLocked;
      this.isNightMode = stateData.isNightMode;
      this.durationTime = stateData.durationTime;
      
      // 更新状态栏颜色（如果夜间模式变化）
      if (this.hostContext) {
        this.setWindowProperties();
      }
      
      hilog.info(DOMAIN, TAG, '播放状态数据应用完成');
    } catch (error) {
      hilog.error(DOMAIN, TAG, `应用播放状态数据失败: ${JSON.stringify(error)}`);
    }
  }

  // 清除分布式存储中的播放状态
  async clearPlaybackStateStorage(): Promise<boolean> {
    try {
      const success = await this.freeFlowService.clearPlaybackState();
      hilog.info(DOMAIN, TAG, `清除播放状态存储: ${success ? '成功' : '失败'}`);
      return success;
    } catch (error) {
      hilog.error(DOMAIN, TAG, `清除播放状态存储失败: ${JSON.stringify(error)}`);
      return false;
    }
  }

  // 获取当前自由流转状态
  getFreeFlowState(): FreeFlowState {
    return this.freeFlowState;
  }

  // 获取发现的设备列表
  getDiscoveredDevices(): DeviceInfo[] {
    return this.discoveredDevices;
  }

  // 获取当前连接的设备
  getConnectedDevice(): DeviceInfo | null {
    return this.connectedDevice;
  }

  // 切换设备列表显示状态
  toggleDeviceListVisibility(): void {
    if (this.freeFlowState === FreeFlowState.DISCOVERING) {
      this.stopDeviceDiscovery();
    } else {
      this.startDeviceDiscovery();
    }
  }

  async cleanup(): Promise<void> {
    try {
      this.stopTimer();
      this.unregisterEventListeners();
      await this.releasePlayer();
      await this.cleanupFreeFlowService();
    } catch (error) {
      hilog.error(0x0000, TAG, `cleanup catch error, code: ${error.code}, message: ${error.message}`);
    }
  }
}
