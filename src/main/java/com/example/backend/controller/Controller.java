// /Users/panwei/Downloads/web-app-sso/web-app-sso/backend

package com.example.backend.controller;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.aliyun.dingtalkoauth2_1_0.models.GetTokenResponse;
import com.aliyun.tea.TeaException;
import com.dingtalk.api.DefaultDingTalkClient;
import com.dingtalk.api.DingTalkClient;
import com.dingtalk.api.request.OapiV2UserGetRequest;
import com.dingtalk.api.request.OapiV2UserGetuserinfoRequest;
import com.dingtalk.api.response.OapiV2UserGetResponse;
import com.dingtalk.api.response.OapiV2UserGetuserinfoResponse;
import com.example.service.GetSpaService;
import com.taobao.api.ApiException;

@RestController
@RequestMapping("/api")
public class Controller {

    private static final Logger log = LoggerFactory.getLogger(Controller.class);

    @Value("${dingtalk.clientId}")
    private String clientId;
    @Value("${dingtalk.clientSecret}")
    private String clientSecret;

    @Autowired
    private GetSpaService getSpaService;

    @GetMapping("/getUserInfo")
    public ResponseEntity<?> getUserInfo(@RequestParam String code, @RequestParam String corpId) {
            
            // 调用远程 SPA 服务
            ResponseEntity<?> spaResponse = getSpaService.callRemoteService(code, corpId);
            if (spaResponse != null) {
                log.info("SPA response: Status={}, Body={}", spaResponse.getStatusCode(), spaResponse.getBody());
                return spaResponse;
            } else {
                log.warn("SPA service call returned null");
                return ResponseEntity.internalServerError().body("获取spa失败");
            }
 
    }

}

