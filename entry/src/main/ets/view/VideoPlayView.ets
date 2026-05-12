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
      this.PlayPauseButton()
      this.TimeSlider()
      this.SpeedButton()
      this.FullScreenButton()
    }
    .width('100%')
    .height('16%')
    .padding(this.isFullScreen ? { left: '36vp', right: '36vp' } : 0)
    .justifyContent(FlexAlign.SpaceBetween)
    .visibility(this.viewModel.isSpeedListVisible ? Visibility.Hidden : Visibility.Visible)
  }

  @Builder
  PlayPauseButton() {
    Row() {
      Image(this.viewModel.playState === PlayerState.PLAYING ?
        $r('app.media.ic_public_pause') : $r('app.media.ic_public_play'))
        .width('25vp')
        .height('25vp')
        .onClick(() => {
          this.viewModel.playState = this.viewModel.togglePlayPause(this.viewModel.playState);
        })
    }
    .width('25vp')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  TimeSlider() {
    Row() {
      Text(getShowTime(this.viewModel.currentTime))
        .fontColor('#FFFFFF')
        .fontSize('12fp')

      Slider({
        value: this.viewModel.currentTime,
        min: 0,
        max: this.viewModel.durationTime
      })
        .width(this.isFullScreen ? '90%' : '70%')
        .selectedColor('#F67609')
        .trackColor('#464642')
        .enabled(!this.viewModel.isSeek)
        .onChange((value: number, mode: SliderChangeMode) => {
          this.viewModel.onSliderChange(value, mode);
        })

      Text(getShowTime(this.viewModel.durationTime))
        .fontColor('#FFFFFF')
        .fontSize('12fp')
    }
    .width(this.isFullScreen ? '90%' : '70%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  SpeedButton() {
    Row() {
      Text(this.viewModel.speedText)
        .fontColor('#FFFFFF')
        .fontSize('14fp')
    }
    .width(this.isFullScreen ? '5%' : '14%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.viewModel.toggleSpeedList();
    })
  }

  @Builder
  FullScreenButton() {
    if (!this.isFullScreen) {
      Row() {
        Image($r('app.media.ic_public_enlarge'))
          .width('25vp')
          .height('25vp')
      }
      .width('8%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .onClick(() => {
        this.isFullScreen = !this.isFullScreen;
      })
    }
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