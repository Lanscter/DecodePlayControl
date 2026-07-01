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

import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;
const TAG = 'ENTRY';

// 播放信息接口
interface PlaybackInfo {
  message: string;
}

// 自由流转数据接口
interface ContinueData {
  action: string;
  timestamp: number;
  sourceDevice: string;
  playbackInfo: PlaybackInfo;
}

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onCreate');
    } catch (error) {
      hilog.error(0x0000, TAG, `onCreate catch error, code: ${error.code}, message: ${error.message}`);
      return;
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageCreate');

    // 应用启动时不强制设置方向，由VideoPlayView根据全屏状态动态控制
    // 只在日志中记录，不实际设置方向，避免与VideoPlayView的方向控制冲突
    hilog.info(DOMAIN, TAG, 'EntryAbility: 应用启动，方向控制交由VideoPlayView管理');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading the content.');
    });

    try {
      windowStage.on('windowStageEvent', (data)=>{
        if (data === window.WindowStageEventType.RESUMED) {
          this.context.eventHub.emit('onForeground');
          // 窗口恢复时，不再强制设置竖屏方向，保持当前方向
          hilog.info(DOMAIN, TAG, '窗口恢复：保持当前方向，不强制设置竖屏');
        } else if (data === window.WindowStageEventType.PAUSED) {
          this.context.eventHub.emit('onBackground');
        } else {
          hilog.info(DOMAIN, TAG, 'The window stage is not paused or resume');
        }
      })
    } catch (error) {
      hilog.error(0x0000, TAG, `windowStageEvent catch error, code: ${error.code}, message: ${error.message}`);
      return;
    }
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onBackground');
  }

  // 自由流转：当用户请求将当前任务迁移到其他设备时调用
  onContinue(wantParam: Record<string, Object>): AbilityConstant.OnContinueResult {
    hilog.info(DOMAIN, TAG, 'onContinue called, wantParam: %{public}s', JSON.stringify(wantParam));
    
    try {
      // 检查是否支持自由流转
      const support = this.checkContinueSupport();
      if (!support) {
        hilog.warn(DOMAIN, TAG, '当前状态不支持自由流转');
        return AbilityConstant.OnContinueResult.MISMATCH;
      }
      
      // 准备迁移数据
      const continueData = this.prepareContinueData();
      if (!continueData) {
        hilog.error(DOMAIN, TAG, '准备迁移数据失败');
        return AbilityConstant.OnContinueResult.MISMATCH;
      }
      
      // 设置迁移数据到wantParam
      wantParam['playbackState'] = continueData;
      
      hilog.info(DOMAIN, TAG, '自由流转数据准备完成');
      return AbilityConstant.OnContinueResult.AGREE;
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `onContinue执行失败: ${JSON.stringify(error)}`);
      return AbilityConstant.OnContinueResult.REJECT;
    }
  }

  // 自由流转：当任务从其他设备迁移到本设备时调用
  onStartContinue(wantParam: Record<string, Object>): void {
    hilog.info(DOMAIN, TAG, 'onStartContinue called, wantParam: %{public}s', JSON.stringify(wantParam));
    
    try {
      // 检查是否有迁移数据
      if (wantParam && wantParam['playbackState']) {
        const playbackState = wantParam['playbackState'];
        hilog.info(DOMAIN, TAG, '接收到播放状态数据: %{public}s', JSON.stringify(playbackState));
        
        // 在实际应用中，这里应该将数据传递给VideoPlayView/VideoPlayViewModel
        // 由于UIAbility和UI组件之间的通信需要额外设计，这里先记录日志
        // 可以通过EventHub或全局状态管理传递数据
        
        // 通过EventHub通知UI组件
        this.context.eventHub.emit('onContinueDataReceived', playbackState);
        
        hilog.info(DOMAIN, TAG, '已发送播放状态数据到UI组件');
      } else {
        hilog.warn(DOMAIN, TAG, '没有接收到播放状态数据');
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, `onStartContinue执行失败: ${JSON.stringify(error)}`);
    }
  }

  // 检查是否支持自由流转
  private checkContinueSupport(): boolean {
    // 这里可以添加业务逻辑检查，例如：
    // 1. 当前是否有正在播放的视频
    // 2. 设备是否支持分布式能力
    // 3. 网络连接状态等
    
    // 暂时返回true，表示支持自由流转
    return true;
  }

  // 准备迁移数据
  private prepareContinueData(): ContinueData | null {
    try {
      // 在实际应用中，这里应该从VideoPlayViewModel获取当前的播放状态
      // 由于UIAbility和ViewModel之间的通信需要额外设计，这里返回示例数据
      // 可以通过全局状态管理或直接访问ViewModel实例来获取真实数据
      
      const continueData: ContinueData = {
        action: 'video_playback',
        timestamp: Date.now(),
        sourceDevice: '当前设备',
        // 在实际应用中，这里应该包含真实的播放状态数据
        // 例如：videoIndex, currentTime, playState等
        playbackInfo: {
          message: '视频播放状态数据'
        } as PlaybackInfo
      };
      
      hilog.info(DOMAIN, TAG, '准备迁移数据: %{public}s', JSON.stringify(continueData));
      return continueData;
      
    } catch (error) {
      hilog.error(DOMAIN, TAG, `准备迁移数据失败: ${JSON.stringify(error)}`);
      return null;
    }
  }
}