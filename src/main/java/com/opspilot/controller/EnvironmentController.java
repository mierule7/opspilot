package com.opspilot.controller;

import com.opspilot.entity.EnvironmentRequest;
import com.opspilot.messaging.EnvironmentRequestProducer;
import com.opspilot.repository.EnvironmentRequestRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

import org.springframework.beans.factory.annotation.Value;

@RestController
@RequestMapping("/api/environments")
public class EnvironmentController {

    @Autowired
    private EnvironmentRequestRepository repository;

    @Autowired
    private EnvironmentRequestProducer producer;

    @Value("${opspilot.messaging.enabled:true}")
    private boolean messagingEnabled;

    @PostMapping
    public ResponseEntity<EnvironmentRequest> requestEnvironment(@RequestBody EnvironmentRequest request) {
        request.setStatus("PENDING");
        EnvironmentRequest saved = repository.save(request);

        if (messagingEnabled) {
            producer.sendEnvironmentRequest(saved);
        } else {
            // Demo Mode: Simulate provisioning immediately
            saved.setStatus("COMPLETED");
            repository.save(saved);
            System.out.println("Demo Mode: Environment request completed synchronously.");
        }

        return ResponseEntity.ok(saved);
    }

    @GetMapping
    public ResponseEntity<List<EnvironmentRequest>> getAllRequests() {
        return ResponseEntity.ok(repository.findAll());
    }
}