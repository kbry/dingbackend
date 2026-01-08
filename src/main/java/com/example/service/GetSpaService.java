package com.example.service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.HttpServerErrorException;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestTemplate;

@Service
public class GetSpaService {
    private static final Logger log = LoggerFactory.getLogger(GetSpaService.class);
    
    @Autowired
    private RestTemplate restTemplate;

    @Value("${spa.service.url}")
    private String spaServiceUrl;

    public ResponseEntity<?> callRemoteService(String code, String corpId) {
        String url = spaServiceUrl;
        // 构建带查询参数的 URL
        StringBuilder urlBuilder = new StringBuilder(url);
        if (code != null || corpId != null) {
            urlBuilder.append("?");
            if (code != null) {
                urlBuilder.append("code=").append(code);
            }
            if (corpId != null) {
                if (code != null) {
                    urlBuilder.append("&");
                }
                urlBuilder.append("corpId=").append(corpId);
            }
        }
        String fullUrl = urlBuilder.toString();
        
        try {
            log.info("Calling remote service: {}", fullUrl);
            ResponseEntity<String> response = restTemplate.getForEntity(fullUrl, String.class);
            log.info("Remote service response: Status={}, Body={}", response.getStatusCode(), response.getBody());
            return response;
        } catch (HttpClientErrorException e) {
            String responseBody = e.getResponseBodyAsString();
            log.warn("HTTP client error when calling remote service {}: Status={}, Response={}", 
                    fullUrl, e.getStatusCode(), responseBody != null ? responseBody : "[no body]");
            return ResponseEntity.status(e.getStatusCode()).body(responseBody != null ? responseBody : "[no body]");
        } catch (HttpServerErrorException e) {
            String responseBody = e.getResponseBodyAsString();
            log.warn("HTTP server error when calling remote service {}: Status={}, Response={}", 
                    fullUrl, e.getStatusCode(), responseBody != null ? responseBody : "[no body]");
            return ResponseEntity.status(e.getStatusCode()).body(responseBody != null ? responseBody : "[no body]");
        } catch (RestClientException e) {
            log.warn("Error calling remote service {}: {}", fullUrl, e.getMessage());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("Error calling remote service: " + e.getMessage());
        } catch (Exception e) {
            log.warn("Unexpected error calling remote service {}: {}", fullUrl, e.getMessage());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("Unexpected error: " + e.getMessage());
        }
    }
}