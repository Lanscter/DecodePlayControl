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
import { resourceManager } from '@kit.LocalizationKit';
import { window, mediaquery } from '@kit.ArkUI';
import { getShowTime } from '../common/TimeUtils';
import { PlayerState } from '../model/PlayerStateModel';
import { CommonConstants as Const } from '../common/CommonConstants';
import { VideoPlayViewModel } from '../viewmodel/VideoPlayViewModel';
import { FreeFlowState, DeviceInfo } from '../viewmodel/FreeFlowService';

const DOMAIN = 0xFF00;
const TAG = 'VideoPlayView';
const FULL_SIZE = '100%';
const NORMAL_SIZE = '100%';
const WIDTH_SIZE = '100%';
const DOUBLE_TAP_INTERVAL = 300; // 双击间隔时间，单位毫秒

// 响应式布局常量 - 用于多端部署适配
const SMALL_SCREEN_BREAKPOINT = 600; // 小屏幕断点（手机）
const MEDIUM_SCREEN_BREAKPOINT = 840; // 中等屏幕断点（平板）
const LARGE_SCREEN_BREAKPOINT = 1200; // 大屏幕断点（平板横屏/PC）

// 响应式尺寸常量
const ICON_SIZE_SMALL = '24vp';      // 小屏幕图标尺寸
const ICON_SIZE_MEDIUM = '28vp';     // 中等屏幕图标尺寸
const ICON_SIZE_LARGE = '32vp';      // 大屏幕图标尺寸

const BUTTON_SIZE_SMALL = '36vp';    // 小屏幕按钮尺寸
const BUTTON_SIZE_MEDIUM = '40vp';   // 中等屏幕按钮尺寸
const BUTTON_SIZE_LARGE = '44vp';    // 大屏幕按钮尺寸

const PADDING_SMALL = '8vp';         // 小屏幕内边距
const PADDING_MEDIUM = '12vp';       // 中等屏幕内边距
const PADDING_LARGE = '16vp';        // 大屏幕内边距

const MARGIN_SMALL = '4vp';          // 小屏幕外边距
const MARGIN_MEDIUM = '8vp';         // 中等屏幕外边距
const MARGIN_LARGE = '12vp';         // 大屏幕外边距

const FONT_SIZE_SMALL = '10fp';      // 小屏幕字体大小
const FONT_SIZE_MEDIUM = '12fp';     // 中等屏幕字体大小
const FONT_SIZE_LARGE = '14fp';      // 大屏幕字体大小

// 类型定义
interface Padding {
  left: string;
  right: string;
}

interface Position {
  x: string;
  y: string;
}

// 颜色常量
const DAY_MODE_BUTTON_BG = '#00000000';        // 日间模式按钮背景（完全透明）
const DAY_MODE_BUTTON_TEXT = '#FFFFFF';        // 日间模式按钮文字颜色（白色）
const DAY_MODE_LOCKED_BUTTON_BG = '#00000000'; // 日间模式锁屏按钮背景（完全透明）
const DAY_MODE_LOCKED_BUTTON_TEXT = '#666666'; // 日间模式锁屏按钮文字

const NIGHT_MODE_BUTTON_BG = '#00000000';      // 夜间模式按钮背景（完全透明）
const NIGHT_MODE_BUTTON_TEXT = '#A0A0A0';      // 夜间模式按钮文字颜色（青灰色）
const NIGHT_MODE_LOCKED_BUTTON_BG = '#00000000'; // 夜间模式锁屏按钮背景（完全透明）
const NIGHT_MODE_LOCKED_BUTTON_TEXT = '#888888'; // 夜间模式锁屏按钮文字

const NIGHT_MODE_CONTROL_BG = '#40000000';     // 夜间模式控制栏背景（25%透明黑色）
const NIGHT_MODE_VIDEO_FILTER = '#80000000';   // 夜间模式视频滤镜（50%透明黑色）

@Component
export struct VideoPlayView {
  @ObjectLink viewModel: VideoPlayViewModel;
  @Link videoSources: resourceManager.RawFileDescriptor[];
  // [Start isFullScreen]
  // The horizontal full-screen playback state flag.
  @Watch('fullScreenSet') @Link isFullScreen: boolean;
  // [End isFullScreen]
  
  // 双击检测相关状态
  @State lastTapTime: number = 0; // 上一次点击的时间戳
  @State tapCount: number = 0; // 点击计数
  @State tapTimerId: number = -1; // 双击检测计时器ID
  
  // 控制栏显示状态
  @State showControls: boolean = true;

  // 循环按钮动画状态
  @State loopAnimating: boolean = false;
  @State loopScale: number = 1.0;

  // 响应式布局状态
  @State screenSizeCategory: string = 'small'; // 'small', 'medium', 'large'
  @State isLandscape: boolean = false;
  // 方向设置状态，防止重复调用导致的冲突
  @State isSettingOrientation: boolean = false;

  // 响应式布局方法
  updateScreenSize(): void {
    try {
      // 简化实现：使用默认值，在实际应用中应该通过mediaquery或window API获取
      // 这里我们假设初始为竖屏手机尺寸
      const defaultWidth = 360; // 默认手机宽度（vp）
      const defaultHeight = 780; // 默认手机高度（vp）
      
      // 在实际应用中，应该通过以下方式获取：
      // 1. 使用mediaquery监听屏幕尺寸变化
      // 2. 使用window.getTopWindow()获取窗口尺寸
      // 3. 使用display.getDefaultDisplaySync()获取屏幕信息
      
      // 暂时使用默认值，后续可以完善
      const windowWidth = defaultWidth;
      const windowHeight = defaultHeight;
      
      // 注意：isLandscape现在由全屏状态控制，不根据窗口尺寸自动判断
      // this.isLandscape = false; // 已移除，由fullScreenSet()控制
      
      // 根据宽度判断屏幕尺寸类别
      const effectiveWidth = windowWidth;
      
      if (effectiveWidth < SMALL_SCREEN_BREAKPOINT) {
        this.screenSizeCategory = 'small';
      } else if (effectiveWidth < MEDIUM_SCREEN_BREAKPOINT) {
        this.screenSizeCategory = 'medium';
      } else {
        this.screenSizeCategory = 'large';
      }
      
      hilog.info(0xFF00, 'VideoPlayView', `屏幕尺寸更新: ${windowWidth}x${windowHeight}, 方向: ${this.isLandscape ? '横屏' : '竖屏'}, 类别: ${this.screenSizeCategory}, 全屏: ${this.isFullScreen}`);
    } catch (error) {
      hilog.error(0xFF00, 'VideoPlayView', `更新屏幕尺寸失败: ${error}`);
    }
  }

  // 获取响应式图标尺寸
  getResponsiveIconSize(): string {
    switch (this.screenSizeCategory) {
      case 'small': return ICON_SIZE_SMALL;
      case 'medium': return ICON_SIZE_MEDIUM;
      case 'large': return ICON_SIZE_LARGE;
      default: return ICON_SIZE_MEDIUM;
    }
  }

  // 获取响应式按钮尺寸
  getResponsiveButtonSize(): string {
    switch (this.screenSizeCategory) {
      case 'small': return BUTTON_SIZE_SMALL;
      case 'medium': return BUTTON_SIZE_MEDIUM;
      case 'large': return BUTTON_SIZE_LARGE;
      default: return BUTTON_SIZE_MEDIUM;
    }
  }

  // 获取响应式内边距
  getResponsivePadding(): string {
    switch (this.screenSizeCategory) {
      case 'small': return PADDING_SMALL;
      case 'medium': return PADDING_MEDIUM;
      case 'large': return PADDING_LARGE;
      default: return PADDING_MEDIUM;
    }
  }

  // 获取响应式外边距
  getResponsiveMargin(): string {
    switch (this.screenSizeCategory) {
      case 'small': return MARGIN_SMALL;
      case 'medium': return MARGIN_MEDIUM;
      case 'large': return MARGIN_LARGE;
      default: return MARGIN_MEDIUM;
    }
  }

  // 获取响应式字体大小
  getResponsiveFontSize(): string {
    switch (this.screenSizeCategory) {
      case 'small': return FONT_SIZE_SMALL;
      case 'medium': return FONT_SIZE_MEDIUM;
      case 'large': return FONT_SIZE_LARGE;
      default: return FONT_SIZE_MEDIUM;
    }
  }

  // 获取视频区域高度（根据屏幕尺寸和方向调整）
  getVideoHeight(): string {
    if (this.isFullScreen) {
      return '100%';
    }
    
    // 根据屏幕尺寸和方向调整视频区域高度
    if (this.isLandscape) {
      // 横屏模式下，视频区域更大
      switch (this.screenSizeCategory) {
        case 'small': return '45%';
        case 'medium': return '50%';
        case 'large': return '55%';
        default: return '50%';
      }
    } else {
      // 竖屏模式下
      switch (this.screenSizeCategory) {
        case 'small': return '35%';
        case 'medium': return '40%';
        case 'large': return '45%';
        default: return '40%';
      }
    }
  }

  // 获取视频选择器高度（根据屏幕尺寸调整）
  getVideoSelectionHeight(): string {
    if (this.isFullScreen) {
      return '0%'; // 全屏时不显示视频选择器
    }
    
    // 根据屏幕尺寸调整视频选择器高度
    switch (this.screenSizeCategory) {
      case 'small': return '35%';
      case 'medium': return '30%';
      case 'large': return '25%';
      default: return '30%';
    }
  }

  // 获取图标容器的负边距（用于垂直居中）
  getIconContainerNegativeMargin(): string {
    // 计算负边距：容器高度的一半（负值）
    const iconSize = this.getResponsiveIconSize();
    // 从字符串中提取数值，例如 '28vp' -> 28
    const sizeValue = parseInt(iconSize);
    const negativeMargin = -sizeValue; // 负值，因为容器高度是图标尺寸的2倍
    return `${negativeMargin}vp`;
  }

  // 获取控制栏内边距（根据屏幕尺寸和方向调整）
  getControlBarPadding(): Padding {
    if (this.isFullScreen) {
      // 全屏模式下使用更大的内边距
      return {
        left: this.isLandscape ? '32vp' : '24vp',
        right: this.isLandscape ? '32vp' : '24vp'
      };
    } else {
      // 非全屏模式下
      if (this.isLandscape) {
        // 横屏模式下使用中等内边距
        switch (this.screenSizeCategory) {
          case 'small': return { left: '16vp', right: '16vp' };
          case 'medium': return { left: '20vp', right: '20vp' };
          case 'large': return { left: '24vp', right: '24vp' };
          default: return { left: '20vp', right: '20vp' };
        }
      } else {
        // 竖屏模式下使用更小的内边距，以增加进度条宽度
        switch (this.screenSizeCategory) {
          case 'small': return { left: '4vp', right: '4vp' };
          case 'medium': return { left: '8vp', right: '8vp' };
          case 'large': return { left: '12vp', right: '12vp' };
          default: return { left: '8vp', right: '8vp' };
        }
      }
    }
  }

  // 获取右侧按钮组宽度（根据屏幕尺寸调整）
  getRightButtonGroupWidth(): string {
    if (this.isLandscape) {
      // 横屏模式下有更多空间，使用更宽的按钮组
      switch (this.screenSizeCategory) {
        case 'small': return '160vp';  // 减少宽度以增加进度条空间
        case 'medium': return '180vp';
        case 'large': return '200vp';
        default: return '180vp';
      }
    } else {
      // 竖屏模式下空间有限，使用更窄的按钮组，以增加进度条宽度
      switch (this.screenSizeCategory) {
        case 'small': return '140vp';  // 减少宽度以增加进度条空间
        case 'medium': return '160vp';
        case 'large': return '180vp';
        default: return '160vp';
      }
    }
  }

  // 获取按钮间外边距（根据屏幕尺寸和全屏状态调整）
  getButtonMargin(): string {
    // 基础边距根据屏幕尺寸
    let margin: number;
    switch (this.screenSizeCategory) {
      case 'small': margin = 4; break;
      case 'medium': margin = 6; break;
      case 'large': margin = 8; break;
      default: margin = 6; break;
    }
    // 非全屏模式下减少边距，以增加进度条宽度
    if (!this.isFullScreen) {
      margin = Math.max(2, margin - 2);
    }
    return `${margin}vp`;
  }

  // 获取锁屏图标位置（根据屏幕尺寸和方向调整）
  getLockIconPosition(): Position {
    if (this.isLandscape) {
      // 横屏模式下，图标位置更靠近边缘
      switch (this.screenSizeCategory) {
        case 'small': return { x: '20vp', y: '50%' };
        case 'medium': return { x: '24vp', y: '50%' };
        case 'large': return { x: '28vp', y: '50%' };
        default: return { x: '24vp', y: '50%' };
      }
    } else {
      // 竖屏模式下
      switch (this.screenSizeCategory) {
        case 'small': return { x: '16vp', y: '50%' };
        case 'medium': return { x: '20vp', y: '50%' };
        case 'large': return { x: '24vp', y: '50%' };
        default: return { x: '20vp', y: '50%' };
      }
    }
  }

  // 获取夜间模式图标位置（根据屏幕尺寸和方向调整）
  getNightModeIconPosition(): Position {
    if (this.isLandscape) {
      // 横屏模式下，图标位置更靠近边缘
      const xPosition = this.isFullScreen ? '92%' : '88%';
      return { x: xPosition, y: '50%' };
    } else {
      // 竖屏模式下
      const xPosition = this.isFullScreen ? '90%' : '85%';
      return { x: xPosition, y: '50%' };
    }
  }

  aboutToAppear(): void {
    this.viewModel.videoSources = this.videoSources;
    this.viewModel.setUIContext(this.getUIContext());
    this.viewModel.initialize();
    
    // 初始化屏幕尺寸
    this.updateScreenSize();
    
    // 根据全屏状态初始化横竖屏状态
    // 全屏时横屏，非全屏时竖屏
    this.isLandscape = this.isFullScreen;
    hilog.info(DOMAIN, TAG, `组件初始化: isFullScreen=${this.isFullScreen}, isLandscape=${this.isLandscape}`);
    
    // 应用启动时根据当前全屏状态设置方向
    // 非全屏时竖屏，全屏时横屏
    hilog.info(DOMAIN, TAG, `aboutToAppear: 根据isFullScreen设置方向，isFullScreen=${this.isFullScreen}`);
    
    // 延迟调用fullScreenSet，确保组件完全加载后再设置方向
    // 避免与系统初始化过程冲突
    // 进一步减少延迟时间以提高响应速度
    setTimeout(() => {
      this.fullScreenSet();
      hilog.info(DOMAIN, TAG, 'aboutToAppear: 延迟设置方向');
    }, 50); // 从100ms减少到50ms
    
    // 监听窗口大小变化
    // 在实际应用中，应该使用mediaquery或window API监听屏幕尺寸变化
    // 这里暂时不实现，保持简化版本
    // try {
    //   // 使用mediaquery监听屏幕尺寸变化
    //   const mediaQuery = mediaquery.matchMediaSync('(orientation: landscape)');
    //   mediaQuery.on('change', (result: mediaquery.MediaQueryResult) => {
    //     this.isLandscape = result.matches;
    //     this.updateScreenSize();
    //   });
    // } catch (error) {
    //   hilog.error(0xFF00, 'VideoPlayView', `监听屏幕方向变化失败: ${error}`);
    // }
  }

  aboutToDisappear(): void {
    this.viewModel.cleanup();
    this.clearTapTimer();
  }

  // 清除双击检测计时器
  clearTapTimer(): void {
    if (this.tapTimerId !== -1) {
      clearTimeout(this.tapTimerId);
      this.tapTimerId = -1;
    }
    this.tapCount = 0;
  }

  // 循环按钮切换动画
  showLoopToggleAnimation(): void {
    this.loopAnimating = true;
    this.loopScale = 0.8;
    
    animateTo({
      duration: 200,
      curve: Curve.EaseOut
    }, () => {
      this.loopScale = 1.2;
    });
    
    setTimeout(() => {
      animateTo({
        duration: 200,
        curve: Curve.EaseIn
      }, () => {
        this.loopScale = 1.0;
        this.loopAnimating = false;
      });
    }, 200);
  }

  // 启动双击检测计时器
  startTapTimer(): void {
    this.tapTimerId = setTimeout(() => {
      // 300ms后没有第二次点击，触发单击事件
      if (this.tapCount === 1) {
        this.handleSingleTap();
      }
      this.clearTapTimer();
    }, DOUBLE_TAP_INTERVAL);
  }

  // 处理点击事件
  onTap(): void {
    const currentTime = new Date().getTime();
    const timeDiff = currentTime - this.lastTapTime;
    
    // 增加点击计数
    this.tapCount++;
    
    if (this.tapCount === 1) {
      // 第一次点击，启动定时器
      this.lastTapTime = currentTime;
      this.startTapTimer();
    } else if (this.tapCount === 2 && timeDiff < DOUBLE_TAP_INTERVAL) {
      // 双击检测：在300ms内第二次点击
      this.handleDoubleTap();
      this.clearTapTimer();
      this.tapCount = 0;
      this.lastTapTime = 0;
    } else {
      // 超过300ms的点击，重置计数
      this.clearTapTimer();
      this.tapCount = 1;
      this.lastTapTime = currentTime;
      this.startTapTimer();
    }
  }

  // 处理单次点击
  handleSingleTap(): void {
    // 如果锁屏状态激活，则不切换控制栏显示
    if (!this.viewModel.isLocked) {
      // 切换控制栏的显示/隐藏状态
      this.showControls = !this.showControls;
    }
  }

  // 处理双击
  handleDoubleTap(): void {
    // 锁屏状态下禁用双击暂停功能
    if (!this.viewModel.isLocked) {
      // 双击视频区域，切换播放/暂停状态
      if (this.viewModel.playState === PlayerState.PLAYING || this.viewModel.playState === PlayerState.PAUSE) {
        this.viewModel.playState = this.viewModel.togglePlayPause(this.viewModel.playState);
      }
    }
  }

  // [Start fullScreenSet]
  fullScreenSet() {
    // Change window orientation and layout when setting full screen.
    // 根据全屏状态设置方向：全屏时固定横屏，非全屏时固定竖屏
    // 使用固定方向，而不是自动旋转方向
    const orientation = this.isFullScreen ? 
      window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT;
    
    hilog.info(DOMAIN, TAG, `fullScreenSet调用: isFullScreen=${this.isFullScreen}, 将设置方向为: ${orientation === window.Orientation.PORTRAIT ? 'PORTRAIT(竖屏)' : 'LANDSCAPE(横屏)'}`);
    
    // 更新横竖屏状态：全屏时横屏，非全屏时竖屏
    this.isLandscape = this.isFullScreen;
    hilog.info(DOMAIN, TAG, `更新isLandscape状态: ${this.isLandscape ? '横屏' : '竖屏'}`);
    
    // 设置方向和全屏布局，使旋转和全屏动画同步进行
    window.getLastWindow(this.getUIContext().getHostContext()).then((topWindow) => {
      // 设置方向锁定标志，防止重复调用
      if (this.isSettingOrientation) {
        hilog.info(DOMAIN, TAG, '方向设置正在进行中，跳过此次调用');
        return;
      }
      
      this.isSettingOrientation = true;
      hilog.info(DOMAIN, TAG, `开始设置方向: ${orientation === window.Orientation.PORTRAIT ? 'PORTRAIT' : 'LANDSCAPE'}`);
      
      // 同时开始方向设置和全屏设置，让两个动画同步进行
      // 使用Promise.race确保两个操作都开始，但不等待完成
      const orientationPromise = topWindow.setPreferredOrientation(orientation).then(() => {
        hilog.info(DOMAIN, TAG, `窗口方向设置成功: ${orientation === window.Orientation.PORTRAIT ? 'PORTRAIT' : 'LANDSCAPE'}`);
      }).catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG, `Failed to set window orientation. Cause: ${error.code}, message: ${error.message}`);
      });
      
      const fullScreenPromise = topWindow.setWindowLayoutFullScreen(this.isFullScreen ? true : false).then(() => {
        hilog.info(DOMAIN, TAG, `setWindowLayoutFullScreen成功: ${this.isFullScreen ? '全屏' : '非全屏'}`);
      }).catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG,
          `Failed to setWindowLayoutFullScreen. Cause: ${error.code}, message: ${error.message}`);
      });
      
      // 两个操作都完成后重置标志
      Promise.all([orientationPromise, fullScreenPromise]).then(() => {
        this.isSettingOrientation = false;
      }).catch(() => {
        this.isSettingOrientation = false;
      });
      
    }).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, `Failed to getLastWindow. Cause: ${error.code}, message: ${error.message}`);
      this.isSettingOrientation = false;
    });
  }

  // [End fullScreenSet]

  build() {
    Column() {
      Stack() {
        this.XComponentView()
        // 夜间模式滤镜层
        if (this.viewModel.isNightMode) {
          Rect()
            .width('100%')
            .height('100%')
            .fill(this.getVideoFilterColor())  // 夜间模式视频滤镜
        }
        // 独立的锁屏图标，显示在视频左侧中间位置，仅在全屏模式下显示
        this.LockIcon()
        // 使用if条件控制控制栏的显示/隐藏，而不是visibility属性
        if (this.showControls) {
          this.ControlOverlay()
        }
        // 使用if条件控制速度列表的显示/隐藏，而不是visibility属性
        if (this.viewModel.isSpeedListVisible) {
          this.SpeedListOverlay()
        }

        
        // 独立的夜间模式图标，显示在视频右侧中间位置
        this.NightModeIcon()
        
        // 设备列表弹窗
        this.DeviceListDialog()
      }
      .width('100%')
      .height(this.isFullScreen ? '100%' : this.getVideoHeight())

      this.VideoSelectionView()
      this.VideoPlaceholderView()
    }
    .height('100%')
    .width('100%')
    .backgroundColor('#000000')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  XComponentView() {
    // [Start XComponent]
    Column() {
      XComponent({
        id: 'playerXC',
        type: XComponentType.SURFACE,
        libraryname: 'player'
      })
        .width(WIDTH_SIZE)
        .height(this.isFullScreen ? NORMAL_SIZE : FULL_SIZE)
    }
    .width(WIDTH_SIZE)
    .height(this.isFullScreen ? NORMAL_SIZE : FULL_SIZE)
    .onClick(() => {
      // 始终处理点击事件，用于双击检测
      this.onTap();
    })
    // [End XComponent]
  }

  @Builder
  ControlOverlay() {
    // 控制栏内容
    Column() {
      this.FullScreenHeaderView()
      Blank()
        .height('60%') // 中间60%空白
        .onClick(() => {
          // 点击空白区域时，触发点击事件处理
          this.onTap();
        })
      this.PlaybackControls()
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .padding({ left: '16vp', right: '16vp' })
    .backgroundColor(this.getControlBarBackgroundColor()) // 夜间模式时使用深色背景
  }

  @Builder
  FullScreenHeaderView() {
    Row() {
      Image($r('app.media.back'))
        .width(this.getResponsiveButtonSize())
        .height(this.getResponsiveButtonSize())
        .hitTestBehavior(1) // 按钮拦截点击事件，防止冒泡到Row
        .onClick(() => {
          // 锁屏状态下不允许退出全屏
          if (!this.viewModel.isLocked) {
            this.isFullScreen = false;
            // 退出全屏时自动解锁
            if (this.viewModel.isLocked) {
              this.viewModel.isLocked = false;
            }
          }
        })

      Text($r('app.string.Video_name'))
        .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF')
        .fontSize('20fp')
        .fontWeight(FontWeight.Medium)
        .margin({ left: '12vp' })
    }
    .width('100%')
    .height('24%')
    .justifyContent(FlexAlign.Start)
    .padding({ left: '36vp' })
    .onClick(() => {
      // 点击标题区域时，触发点击事件处理
      this.onTap();
    })
    .visibility(this.isFullScreen ? Visibility.Visible : Visibility.Hidden)
  }

  @Builder
  PlaybackControls() {
    Row() {
      // 左侧：播放按钮
      Row() {
        this.PlayPauseButton()
      }
      .justifyContent(FlexAlign.Start)
      
      // 中间：时间滑块区域 - 占据大部分空间
      Row() {
        this.TimeSlider()
      }
      .layoutWeight(1)  // 占据所有剩余空间
      .margin({ left: this.getButtonMargin(), right: this.getButtonMargin() })  // 响应式边距
      
      // 右侧：功能按钮组 - 调整宽度以适应4个按钮
      Row() {
        this.LoopButton()
        this.SpeedButton()
        this.FreeFlowButton()
        this.FullScreenButton()
      }
      .width(this.getRightButtonGroupWidth())  // 响应式按钮组宽度
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .height('16%')
    .padding(this.getControlBarPadding())
    .justifyContent(FlexAlign.SpaceBetween)
    .visibility(this.viewModel.isSpeedListVisible ? Visibility.Hidden : Visibility.Visible)
  }

  @Builder
  PlayPauseButton() {
    Row() {
      Image(this.viewModel.playState === PlayerState.PLAYING ?
        (this.viewModel.isNightMode ? $r('app.media.ic_public_pause_night') : $r('app.media.ic_public_pause')) : 
        (this.viewModel.isNightMode ? $r('app.media.ic_public_play_night') : $r('app.media.ic_public_play')))
        .width(this.getResponsiveIconSize())  // 响应式图标尺寸
        .height(this.getResponsiveIconSize())
        .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
        .onClick(() => {
          // 锁屏状态下禁用播放/暂停功能
          if (!this.viewModel.isLocked) {
            this.viewModel.playState = this.viewModel.togglePlayPause(this.viewModel.playState);
          }
        })
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
  }

  @Builder
  TimeSlider() {
    Row() {
      // 当前时间 - 优化宽度
      Text(getShowTime(this.viewModel.currentTime))
        .fontColor(this.getButtonTextColor())
        .fontSize('10fp')  // 稍微增大字体
        .width('36vp')     // 进一步减小宽度
        .textAlign(TextAlign.End)
        .margin({ right: '4vp' })  // 减小边距

      // 进度条 - 使用弹性布局占据剩余空间
      Row() {
        Slider({
          value: this.viewModel.currentTime,
          min: 0,
          max: this.viewModel.durationTime
        })
          .width('100%')
          .selectedColor(this.viewModel.isLocked ? '#666666' : (this.viewModel.isNightMode ? '#336699' : '#F67609'))  // 锁屏时使用灰色，夜间模式使用深蓝色
          .trackColor(this.viewModel.isNightMode ? '#333333' : '#464642')
          .blockColor(this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF')  // 滑块颜色：夜间青灰色，日间白色
          .enabled(!this.viewModel.isSeek && !this.viewModel.isLocked)  // 锁屏时禁用
          .onChange((value: number, mode: SliderChangeMode) => {
            // 锁屏状态下禁用进度条拖动
            if (!this.viewModel.isLocked) {
              this.viewModel.onSliderChange(value, mode);
            }
          })
      }
      .layoutWeight(1)  // 占据剩余空间
      .height('100%')
      .justifyContent(FlexAlign.Center)

      // 总时间 - 优化宽度
      Text(getShowTime(this.viewModel.durationTime))
        .fontColor(this.getButtonTextColor())
        .fontSize('10fp')  // 稍微增大字体
        .width('36vp')     // 进一步减小宽度
        .textAlign(TextAlign.Start)
        .margin({ left: '4vp' })  // 减小边距
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  SpeedButton() {
    Row() {
      Text(this.viewModel.speedText)
        .fontColor(this.getButtonTextColor())  // 根据夜间模式切换文字颜色
        .fontSize('14fp')  // 与循环按钮保持一致
        .fontWeight(FontWeight.Medium)  // 中等粗细
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
    .onClick(() => {
      // 锁屏状态下禁用速度选择功能
      if (!this.viewModel.isLocked) {
        this.viewModel.toggleSpeedList();
      }
    })
  }

  @Builder
  LoopButton() {
    Row() {
      // 循环按钮 - 使用文字"循环"
      Text('循环')
        .fontColor(this.viewModel.isLocked ? '#666666' : (this.viewModel.isLoopEnabled ? (this.viewModel.isNightMode ? '#336699' : '#F67609') : (this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF')))  // 锁屏时为深灰色，启用时根据夜间模式切换颜色，禁用时根据夜间模式切换颜色
        .fontSize('14fp')  // 字体大小
        .fontWeight(FontWeight.Medium)  // 中等粗细
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .scale({ x: this.loopScale, y: this.loopScale })
        .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
      
      // 动画效果层
      if (this.loopAnimating) {
        Circle()
          .width('36vp')  // 增大动画层
          .height('36vp')
          .fill('#00000000') // 完全透明背景
          .scale({ x: this.loopScale, y: this.loopScale })
          .opacity(0.8)
      }
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
    .onClick(() => {
      // 锁屏状态下禁用循环功能
      if (!this.viewModel.isLocked) {
        // 切换循环模式
        this.viewModel.toggleLoopMode();
        // 添加点击动画效果
        this.showLoopToggleAnimation();
      }
    })
  }

  @Builder
  LockIcon() {
    // 独立的锁屏图标，显示在视频左侧中间位置
    // 只在全屏模式下显示
    if (this.isFullScreen) {
      Column() {
        Row() {
          // 锁屏图标 - 使用SVG图标
          Image(this.viewModel.isLocked ? $r('app.media.ic_public_lock') : 
                (this.viewModel.isNightMode ? $r('app.media.ic_public_unlock_night') : $r('app.media.ic_public_unlock')))
            .width(this.getResponsiveIconSize())
            .height(this.getResponsiveIconSize())
        }
        .width(`calc(${this.getResponsiveIconSize()} * 2)`)  // 图标容器大小（图标尺寸的2倍）
        .height(`calc(${this.getResponsiveIconSize()} * 2)`)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        // 锁屏状态下使用不同的背景色来区分状态
        .backgroundColor('#00000000')  // 完全透明背景 


        .borderRadius(`calc(${this.getResponsiveIconSize()} * 2 / 2)`)  // 圆形，半径为容器宽度的一半
        .onClick(() => {
          // 切换锁屏模式
          this.viewModel.toggleLockMode();
          // 当激活锁屏时，确保控制栏显示
          if (this.viewModel.isLocked) {
            this.showControls = true;
          }
        })
      }
      .position(this.getLockIconPosition())  // 响应式位置
      .margin({ top: this.getIconContainerNegativeMargin() })  // 向上偏移一半高度以居中
      .zIndex(1003)  // 确保显示在最上层，高于控制栏(1001)和夜间模式图标(1002)
    }
  }

  @Builder
  NightModeIcon() {
    // 独立的夜间模式图标，显示在视频右侧中间位置
    // 始终显示，不限于全屏模式
    Column() {
      Row() {
        // 夜间模式图标 - 使用SVG图标
        Image(this.viewModel.isNightMode ? $r('app.media.ic_night_mode_night') : $r('app.media.ic_night_mode_day'))
          .width(this.getResponsiveIconSize())
          .height(this.getResponsiveIconSize())
          .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
      }
      .width(`calc(${this.getResponsiveIconSize()} * 2)`)  // 图标容器大小（图标尺寸的2倍）
      .height(`calc(${this.getResponsiveIconSize()} * 2)`)
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .backgroundColor('#00000000')  // 完全透明背景
      .borderRadius(`calc(${this.getResponsiveIconSize()} * 2 / 2)`)  // 圆形，半径为容器宽度的一半
      .onClick(() => {
        // 锁屏状态下禁用夜间模式切换
        if (!this.viewModel.isLocked) {
          // 切换夜间模式
          console.log('夜间模式按钮被点击');
          this.viewModel.toggleNightMode();
        }
      })
    }
    .position(this.getNightModeIconPosition())  // 响应式位置
    .margin({ top: this.getIconContainerNegativeMargin() })  // 向上偏移一半高度以居中
    .zIndex(1002)  // 确保显示在最上层
  }

  @Builder
  FullScreenButton() {
    Row() {
      // 使用修复后的SVG图标
      // 版本2：最大化/最小化符号
      // 全屏时显示"🗕"（最小化按钮，退出全屏）
      // 正常时显示"🗖"（最大化按钮，进入全屏）
      Text(this.isFullScreen ? '🗕' : '🗖')
        .fontSize('20fp')
        .fontColor(this.getButtonTextColor())  // 根据夜间模式切换文字颜色
        .fontWeight(FontWeight.Bold)
        .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度，与其他按钮保持一致
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
    .onClick(() => {
      // 锁屏状态下禁用全屏切换功能
      if (!this.viewModel.isLocked) {
        console.log('Fullscreen button clicked, current isFullScreen:', this.isFullScreen);
        this.isFullScreen = !this.isFullScreen;
        console.log('After toggle, isFullScreen:', this.isFullScreen);
        // 退出全屏时自动解锁
        if (!this.isFullScreen && this.viewModel.isLocked) {
          this.viewModel.isLocked = false;
        }
      }
    })
  }

  @Builder
  NightModeButton() {
    Row() {
      // 夜间模式按钮 - 使用SVG图标
      // 日间模式显示太阳图标（白色），表示当前是日间模式
      // 夜间模式显示月亮图标（青灰色），表示当前是夜间模式
      Image(this.viewModel.isNightMode ? $r('app.media.ic_night_mode_night') : $r('app.media.ic_night_mode_day'))
        .width(this.getResponsiveIconSize())
        .height(this.getResponsiveIconSize())
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度，与其他按钮保持一致
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
    .onClick(() => {
      // 锁屏状态下禁用夜间模式切换
      if (!this.viewModel.isLocked) {
        this.viewModel.toggleNightMode();
      }
    })
  }

  @Builder
  SpeedListOverlay() {
    Row() {
      Column() {
        List({ space: 0, initialIndex: 2 }) {
          ForEach(Const.VIDEO_SPEED_ARR, (item: number, index: number) => {
            ListItem() {
              Column() {
                Text(Const.VIDEO_SPEED_TEXT_ARR[index])
                  .fontSize('16fp')
                  .fontColor(this.viewModel.chooseSpeed === item ? (this.viewModel.isNightMode ? '#336699' : '#F67609') : (this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF'))
              }
              .width('100%')
              .height('50vp')
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                // 锁屏状态下禁用速度选择
                if (!this.viewModel.isLocked) {
                  this.viewModel.onSpeedSelected(item, index);
                }
              })
            }
          }, (item: number, index: number) => {
            return 'item: ' + item.toString() + 'index: ' + index.toString();
          })
        }
        .width('100%')
        .height('100%')
        .stackFromEnd(true)
        .divider({
          strokeWidth: 0.1,
          color: this.viewModel.isNightMode ? '#444444' : '#EEEEEE',
          endMargin: 16,
          startMargin: 16
        })
      }
      .width(this.isFullScreen ? '180vp' : '120vp')
      .height('100%')
      .padding({ top: '16vp', bottom: '36vp' })
      .justifyContent(FlexAlign.End)
      .backgroundColor('#00000000')
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .onClick(() => {
      // 锁屏状态下也允许关闭速度列表
      this.viewModel.hideSpeedList();
    })
  }

  @Builder
  VideoSelectionView() {
    Column() {
      Row() {
        Text($r('app.string.Video_name'))
          .fontSize('24fp')
          .fontWeight(FontWeight.Bold)
          .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF')
      }
      .width('100%')
      .height('25%')
      .justifyContent(FlexAlign.Start)
      .padding({ left: '20vp', right: '20vp' })

      Row() {
        Text($r('app.string.Episodes'))
          .fontSize('16fp')
          .fontWeight(FontWeight.Regular)
          .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF')
      }
      .width('100%')
      .height('20%')
      .padding({ left: '20vp', right: '20vp' })

      Row() {
        List({ space: '16vp', initialIndex: 0 }) {
          ForEach(this.videoSources, (item: resourceManager.RawFileDescriptor, index: number) => {
            ListItem() {
              Column() {
                Text((index + 1).toString())
                  .fontSize('20fp')
                  .fontColor(this.viewModel.chooseNumber === index && this.viewModel.isUse ? (this.viewModel.isNightMode ? '#336699' : '#F67609') : (this.viewModel.isNightMode ? '#A0A0A0' : '#FFFFFF'))
              }
              .width(40)
              .height(40)
              .backgroundColor('#00000000')
              .borderRadius($r('sys.float.corner_radius_level5'))
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .borderColor(this.viewModel.chooseNumber === index && this.viewModel.isUse ? (this.viewModel.isNightMode ? '#336699' : '#F67609') : (this.viewModel.isNightMode ? '#2A2A2A' : '#3B3A37'))
              .borderWidth(1)
              .onClick(() => {
                this.onVideoSelected(index, item);
              })
            }
          }, (item: resourceManager.RawFileDescriptor, index: number) => {
            return 'item: ' + item.toString() + 'index: ' + index.toString();
          })
        }
        .width('100%')
        .height('100%')
        .listDirection(Axis.Horizontal)
        .enabled(this.viewModel.isSwitchEnable)
      }
      .width('100%')
      .height('30%')
      .padding({ left: '20vp', right: '20vp' })
    }
    .width('100%')
    .height(this.getVideoSelectionHeight())
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [[0x1b1a1c, 0], [0x000000, 0.5]]
    })
    .visibility(this.isFullScreen ? Visibility.Hidden : Visibility.Visible)
  }

  // 获取按钮背景色
  getButtonBackgroundColor(): string {
    if (this.viewModel.isLocked) {
      return this.viewModel.isNightMode ? NIGHT_MODE_LOCKED_BUTTON_BG : DAY_MODE_LOCKED_BUTTON_BG;
    }
    return this.viewModel.isNightMode ? NIGHT_MODE_BUTTON_BG : DAY_MODE_BUTTON_BG;
  }

  // 获取按钮文字颜色
  getButtonTextColor(): string {
    if (this.viewModel.isLocked) {
      return this.viewModel.isNightMode ? NIGHT_MODE_LOCKED_BUTTON_TEXT : DAY_MODE_LOCKED_BUTTON_TEXT;
    }
    return this.viewModel.isNightMode ? NIGHT_MODE_BUTTON_TEXT : DAY_MODE_BUTTON_TEXT;
  }

  // 获取控制栏背景色
  getControlBarBackgroundColor(): string {
    return this.viewModel.isNightMode ? NIGHT_MODE_CONTROL_BG : '#00000000';
  }

  // 获取视频滤镜颜色
  getVideoFilterColor(): string {
    return this.viewModel.isNightMode ? NIGHT_MODE_VIDEO_FILTER : '#00000000';
  }

  @Builder
  VideoPlaceholderView() {
    Blank()
      .width('100%')
      .height('55%')
      .backgroundColor('#000000')
      .visibility(this.isFullScreen ? Visibility.Hidden : Visibility.Visible)
  }

  private async onVideoSelected(index: number, rawDes: resourceManager.RawFileDescriptor): Promise<void> {
    // 锁屏状态下禁用视频选择
    if (!this.viewModel.isLocked) {
      const newState = await this.viewModel.onVideoSelected(index, rawDes);
      if (newState !== null) {
        this.viewModel.playState = newState;
      }
    }
  }

  @Builder
  FreeFlowButton() {
    Row() {
      // 流转按钮 - 使用文字"流转"
      Text($r('app.string.free_flow_button'))
        .fontColor(this.getButtonTextColor())  // 根据夜间模式切换文字颜色
        .fontSize('14fp')  // 与其他按钮保持一致
        .fontWeight(FontWeight.Medium)
        .opacity(this.viewModel.isLocked ? 0.5 : 1.0)  // 锁屏时降低透明度
    }
    .width(this.getResponsiveButtonSize())  // 响应式按钮宽度，与其他按钮保持一致
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor(this.getButtonBackgroundColor())  // 根据夜间模式切换背景色
    .onClick(() => {
      // 锁屏状态下禁用流转功能
      if (!this.viewModel.isLocked) {
        console.log('Free flow button clicked');
        // 切换设备列表显示状态
        this.viewModel.toggleDeviceListVisibility();
      }
    })
  }

  @Builder
  DeviceListDialog() {
    // 设备选择弹窗
    if (this.viewModel.isDeviceListVisible) {
      Column() {
        // 标题
        Row() {
          Text($r('app.string.free_flow_select_device'))
            .fontSize('18fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#333333')
            .layoutWeight(1)
          
          // 关闭按钮
          Text('×')
            .fontSize('24fp')
            .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#333333')
            .onClick(() => {
              this.viewModel.isDeviceListVisible = false;
              this.viewModel.stopDeviceDiscovery();
            })
        }
        .width('100%')
        .height('15%')
        .justifyContent(FlexAlign.SpaceBetween)
        .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })

        // 设备列表
        if (this.viewModel.discoveredDevices.length > 0) {
          Column() {
            ForEach(this.viewModel.discoveredDevices, (device: DeviceInfo) => {
              Row() {
                Text(device.deviceName)
                  .fontSize('16fp')
                  .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#333333')
                  .layoutWeight(1)
                
                // 连接状态指示器
                if (this.viewModel.freeFlowState === FreeFlowState.CONNECTING && 
                    this.viewModel.getConnectedDevice()?.deviceId === device.deviceId) {
                  Text($r('app.string.free_flow_connecting'))
                    .fontSize('14fp')
                    .fontColor('#F67609')
                } else if (this.viewModel.freeFlowState === FreeFlowState.CONNECTED && 
                          this.viewModel.getConnectedDevice()?.deviceId === device.deviceId) {
                  Text('✓')
                    .fontSize('16fp')
                    .fontColor('#4CAF50')
                }
              }
              .width('100%')
              .height('48vp')
              .padding({ left: '16vp', right: '16vp' })
              .backgroundColor(this.viewModel.isNightMode ? '#2A2A2A' : '#F5F5F5')
              .borderRadius('8vp')
              .onClick(() => {
                if (this.viewModel.freeFlowState !== FreeFlowState.CONNECTING && 
                    this.viewModel.freeFlowState !== FreeFlowState.TRANSFERRING) {
                  // 开始流转到选中的设备
                  this.viewModel.startFlowToDevice(device.deviceId);
                }
              })
            }, (device: DeviceInfo) => device.deviceId)
          }
          .width('100%')
          .height('70%')
        } else {
          // 无设备提示
          Column() {
            Text($r('app.string.free_flow_no_devices'))
              .fontSize('16fp')
              .fontColor(this.viewModel.isNightMode ? '#A0A0A0' : '#666666')
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .height('70%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        }

        // 底部按钮
        Row() {
          // 重新扫描按钮
          Text('重新扫描')
            .fontSize('16fp')
            .fontColor('#F67609')
            .fontWeight(FontWeight.Medium)
            .padding({ left: '24vp', right: '24vp', top: '12vp', bottom: '12vp' })
            .backgroundColor(this.viewModel.isNightMode ? '#333333' : '#F0F0F0')
            .borderRadius('24vp')
            .onClick(() => {
              this.viewModel.startDeviceDiscovery();
            })
        }
        .width('100%')
        .height('15%')
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
      }
      .width('80%')
      .height('60%')
      .backgroundColor(this.viewModel.isNightMode ? '#1A1A1A' : '#FFFFFF')
      .borderRadius('16vp')
      .shadow({ radius: 24, color: '#000000', offsetX: 0, offsetY: 4 })
      .position({ x: '10%', y: '20%' })
      .zIndex(1000)
    }
  }
}
