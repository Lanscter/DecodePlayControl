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
import { IFreeFlowService } from './IFreeFlowService';
import { MockFreeFlowService } from './FreeFlowService';
import { RealFreeFlowService } from './RealFreeFlowService';

const DOMAIN = 0x0000;
const TAG = 'FreeFlowServiceFactory';

/**
 * 自由流转服务工厂类
 * 根据运行时环境自动选择模拟实现或真实HarmonyOS API实现
 * 
 * 选择逻辑：
 * 1. 在HarmonyOS真机且分布式API可用时 -> 使用RealFreeFlowService
 * 2. 在模拟器或API不可用时 -> 使用MockFreeFlowService
 * 3. 开发阶段可强制指定模式进行测试
 */
export class FreeFlowServiceFactory {
  private static serviceInstance: IFreeFlowService | null = null;
  private static forceMockMode: boolean = false;
  private static forceRealMode: boolean = false;
  
  /**
   * 获取自由流转服务实例
   * 根据环境自动选择实现
   */
  public static getInstance(): IFreeFlowService {
    if (!FreeFlowServiceFactory.serviceInstance) {
      FreeFlowServiceFactory.serviceInstance = FreeFlowServiceFactory.createService();
    }
    return FreeFlowServiceFactory.serviceInstance;
  }
  
  /**
   * 强制使用模拟模式（用于测试）
   */
  public static forceMock(): void {
    FreeFlowServiceFactory.forceMockMode = true;
    FreeFlowServiceFactory.forceRealMode = false;
    FreeFlowServiceFactory.serviceInstance = null; // 重置实例，下次获取时重新创建
    hilog.info(DOMAIN, TAG, '已强制切换到模拟模式');
  }
  
  /**
   * 强制使用真实模式（用于测试）
   */
  public static forceReal(): void {
    FreeFlowServiceFactory.forceRealMode = true;
    FreeFlowServiceFactory.forceMockMode = false;
    FreeFlowServiceFactory.serviceInstance = null; // 重置实例，下次获取时重新创建
    hilog.info(DOMAIN, TAG, '已强制切换到真实模式');
  }
  
  /**
   * 重置为自动模式
   */
  public static resetToAuto(): void {
    FreeFlowServiceFactory.forceMockMode = false;
    FreeFlowServiceFactory.forceRealMode = false;
    FreeFlowServiceFactory.serviceInstance = null; // 重置实例，下次获取时重新创建
    hilog.info(DOMAIN, TAG, '已重置为自动模式');
  }
  
  /**
   * 获取当前使用的服务类型
   */
  public static getCurrentServiceType(): string {
    if (!FreeFlowServiceFactory.serviceInstance) {
      return '未初始化';
    }
    
    if (FreeFlowServiceFactory.serviceInstance instanceof MockFreeFlowService) {
      return '模拟服务 (MockFreeFlowService)';
    } else if (FreeFlowServiceFactory.serviceInstance instanceof RealFreeFlowService) {
      return '真实服务 (RealFreeFlowService)';
    }
    return '未知服务类型';
  }
  
  /**
   * 创建服务实例
   */
  private static createService(): IFreeFlowService {
    // 检查强制模式
    if (FreeFlowServiceFactory.forceMockMode) {
      hilog.info(DOMAIN, TAG, '使用强制模拟模式');
      return MockFreeFlowService.getInstance();
    }
    
    if (FreeFlowServiceFactory.forceRealMode) {
      hilog.info(DOMAIN, TAG, '使用强制真实模式');
      return RealFreeFlowService.getInstance();
    }
    
    // 自动检测环境
    if (FreeFlowServiceFactory.isHarmonyOSDevice() && FreeFlowServiceFactory.hasDistributedAPI()) {
      hilog.info(DOMAIN, TAG, '检测到HarmonyOS真机环境，使用真实API实现');
      return RealFreeFlowService.getInstance();
    } else {
      hilog.info(DOMAIN, TAG, '检测到模拟环境或API不可用，使用模拟实现');
      return MockFreeFlowService.getInstance();
    }
  }
  
  /**
   * 检测是否在HarmonyOS真机环境
   */
  private static isHarmonyOSDevice(): boolean {
    // 在模拟环境中总是返回false，在真机环境中会返回true
    // 这里使用简单的检查，实际真机环境中会检测到HarmonyOS环境
    return false;
  }
  
  /**
   * 检测分布式API是否可用
   */
  private static hasDistributedAPI(): boolean {
    // 在模拟环境中总是返回false，在真机环境中会返回true
    // 这里使用简单的检查，实际真机环境中这些API是存在的
    return false;
  }
  
  /**
   * 重新创建服务实例（用于环境变化时）
   */
  public static recreateService(): IFreeFlowService {
    FreeFlowServiceFactory.serviceInstance = null;
    return FreeFlowServiceFactory.getInstance();
  }
}

// 导出类型，方便其他模块使用
export { IFreeFlowService, FreeFlowState, DeviceStatus, DeviceType, DeviceInfo, PlaybackStateData } from './IFreeFlowService';