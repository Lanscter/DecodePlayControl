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
import { window } from '@kit.ArkUI';
import { getShowTime } from '../common/TimeUtils';
import { PlayerState } from '../model/PlayerStateModel';
import { CommonConstants as Const } from '../common/CommonConstants';
import { VideoPlayViewModel } from '../viewmodel/VideoPlayViewModel';

const DOMAIN = 0xFF00;
const TAG = 'VideoPlayView';
const FULL_SIZE = '100%';
const NORMAL_SIZE = '100%';
const WIDTH_SIZE = '100%';
const DOUBLE_TAP_INTERVAL = 300; // 双击间隔时间，单位毫秒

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

  aboutToAppear(): void {
    this.viewModel.videoSources = this.videoSources;
    this.viewModel.setUIContext(this.getUIContext());
    this.viewModel.initialize();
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
    // 切换控制栏的显示/隐藏状态
    this.showControls = !this.showControls;
  }

  // 处理双击
  handleDoubleTap(): void {
    // 双击视频区域，切换播放/暂停状态
    if (this.viewModel.playState === PlayerState.PLAYING || this.viewModel.playState === PlayerState.PAUSE) {
      this.viewModel.playState = this.viewModel.togglePlayPause(this.viewModel.playState);
    }
  }

  // [Start fullScreenSet]
  fullScreenSet() {
    // Change window orientation and layout when setting full screen.
    window.getLastWindow(this.getUIContext().getHostContext()).then((topWindow) => {
      topWindow.setPreferredOrientation(this.isFullScreen ?
        window.Orientation.AUTO_ROTATION_LANDSCAPE : window.Orientation.PORTRAIT).catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG, `Failed to setPreferredOrientation. Cause: ${error.code}, message: ${error.message}`);
      });
      topWindow.setWindowLayoutFullScreen(this.isFullScreen ? true : false).catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG,
          `Failed to setWindowLayoutFullScreen. Cause: ${error.code}, message: ${error.message}`);
      });
    }).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, `Failed to getLastWindow. Cause: ${error.code}, message: ${error.message}`);
    });
  }
  // [End fullScreenSet]

  build() {
    Column() {
      Stack() {
        this.XComponentView()
        // 使用if条件控制控制栏的显示/隐藏，而不是visibility属性
        if (this.showControls) {
          this.ControlOverlay()
        }
        // 使用if条件控制速度列表的显示/隐藏，而不是visibility属性
        if (this.viewModel.isSpeedListVisible) {
          this.SpeedListOverlay()
        }
      }
      .width('100%')
      .height(this.isFullScreen ? '100%' : '35%')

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
    .backgroundColor('#00000000') // 完全透明背景
  }

  @Builder
  FullScreenHeaderView() {
    Row() {
      Image($r('app.media.back'))
        .width('40vp')
        .height('40vp')
        .hitTestBehavior(1) // 按钮拦截点击事件，防止冒泡到Row
        .onClick(() => {
          this.isFullScreen = false;
        })

      Text($r('app.string.Video_name'))
        .fontColor('#FFFFFF')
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
      // 左侧：播放按钮 - 固定宽度
      this.PlayPauseButton()
      
      // 中间：时间滑块区域 - 占据大部分空间
      Row() {
        this.TimeSlider()
      }
      .layoutWeight(1)  // 占据所有剩余空间
      .margin({ left: '6vp', right: '6vp' })  // 进一步减小边距
      
      // 右侧：功能按钮组 - 调整宽度以适应更大的按钮
      Row() {
        this.LoopButton()
        this.SpeedButton()
        this.FullScreenButton()
      }
      .width('125vp')  // 增加宽度以适应更大的按钮
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .height('16%')
    .padding(this.isFullScreen ? { left: '24vp', right: '24vp' } : { left: '12vp', right: '12vp' })
    .justifyContent(FlexAlign.SpaceBetween)
    .visibility(this.viewModel.isSpeedListVisible ? Visibility.Hidden : Visibility.Visible)
  }

  @Builder
  PlayPauseButton() {
    Row() {
      Image(this.viewModel.playState === PlayerState.PLAYING ?
        $r('app.media.ic_public_pause') : $r('app.media.ic_public_play'))
        .width('28vp')  // 进一步增大图标
        .height('28vp')
        .onClick(() => {
          this.viewModel.playState = this.viewModel.togglePlayPause(this.viewModel.playState);
        })
    }
    .width('40vp')  // 进一步增大宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#10F67609')  // 使用 ARGB 格式：10 = 6% 透明度，F67609 = 橙色
  }

  @Builder
  TimeSlider() {
    Row() {
      // 当前时间 - 优化宽度
      Text(getShowTime(this.viewModel.currentTime))
        .fontColor('#FFFFFF')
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
          .selectedColor('#F67609')
          .trackColor('#464642')
          .enabled(!this.viewModel.isSeek)
          .onChange((value: number, mode: SliderChangeMode) => {
            this.viewModel.onSliderChange(value, mode);
          })
      }
      .layoutWeight(1)  // 占据剩余空间
      .height('100%')
      .justifyContent(FlexAlign.Center)

      // 总时间 - 优化宽度
      Text(getShowTime(this.viewModel.durationTime))
        .fontColor('#FFFFFF')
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
        .fontColor('#FFFFFF')
        .fontSize('14fp')  // 与循环按钮保持一致
        .fontWeight(FontWeight.Medium)  // 中等粗细
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('40vp')  // 按钮宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor('#10F67609')  // 使用 ARGB 格式：10 = 6% 透明度，F67609 = 橙色
    .onClick(() => {
      this.viewModel.toggleSpeedList();
    })
  }

  @Builder
  LoopButton() {
    Row() {
      // 循环按钮 - 使用文字"循环"
      Text('循环')
        .fontColor(this.viewModel.isLoopEnabled ? '#F67609' : '#CCCCCC')  // 启用时为橙色，禁用时为灰色
        .fontSize('14fp')  // 字体大小
        .fontWeight(FontWeight.Medium)  // 中等粗细
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .scale({ x: this.loopScale, y: this.loopScale })
      
      // 动画效果层
      if (this.loopAnimating) {
        Circle()
          .width('36vp')  // 增大动画层
          .height('36vp')
          .fill('#20F67609') // 使用 ARGB 格式：20 = 13% 透明度，F67609 = 橙色
          .scale({ x: this.loopScale, y: this.loopScale })
          .opacity(0.8)
      }
    }
    .width('40vp')  // 按钮宽度
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor('#10F67609')  // 与其他按钮保持一致，使用浅橙色背景
    .onClick(() => {
      // 切换循环模式
      this.viewModel.toggleLoopMode();
      // 添加点击动画效果
      this.showLoopToggleAnimation();
    })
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
        .fontColor('#FFFFFF')
        .fontWeight(FontWeight.Bold)
    }
    .width('40vp')  // 与其他按钮保持一致
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)  // 垂直居中
    .backgroundColor('#10F67609')  // 添加背景色，与其他按钮保持一致
    .onClick(() => {
      console.log('Fullscreen button clicked, current isFullScreen:', this.isFullScreen);
      this.isFullScreen = !this.isFullScreen;
      console.log('After toggle, isFullScreen:', this.isFullScreen);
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
                  .fontColor(this.viewModel.chooseSpeed === item ? '#F67609' : '#FFFFFF')
              }
              .width('100%')
              .height('50vp')
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.viewModel.onSpeedSelected(item, index);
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
          color: '#EEEEEE',
          endMargin: 16,
          startMargin: 16
        })
      }
      .width(this.isFullScreen ? '180vp' : '120vp')
      .height('100%')
      .padding({ top: '16vp', bottom: '36vp' })
      .justifyContent(FlexAlign.End)
      .backgroundColor('#08ffffff')
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .onClick(() => {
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
          .fontColor('#FFFFFF')
      }
      .width('100%')
      .height('25%')
      .justifyContent(FlexAlign.Start)
      .padding({ left: '20vp', right: '20vp' })

      Row() {
        Text($r('app.string.Episodes'))
          .fontSize('16fp')
          .fontWeight(FontWeight.Regular)
          .fontColor('#FFFFFF')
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
                  .fontColor(this.viewModel.chooseNumber === index && this.viewModel.isUse ? '#F67609' : '#FFFFFF')
              }
              .width(40)
              .height(40)
              .backgroundColor('#3B3A37')
              .borderRadius($r('sys.float.corner_radius_level5'))
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .borderColor(this.viewModel.chooseNumber === index && this.viewModel.isUse ? '#F67609' : '#3B3A37')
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
    .height('35%')
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [[0x1b1a1c, 0], [0x000000, 0.5]]
    })
    .visibility(this.isFullScreen ? Visibility.Hidden : Visibility.Visible)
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
    const newState = await this.viewModel.onVideoSelected(index, rawDes);
    if (newState !== null) {
      this.viewModel.playState = newState;
    }
  }
}