package com.bigdata.platform.query.web;

import com.bigdata.platform.query.service.QueryService;
import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api")
public class QueryController {

  private final QueryService queryService;

  public QueryController(QueryService queryService) {
    this.queryService = queryService;
  }

  @GetMapping("/health")
  public Map<String, String> health() {
    return Map.of("status", "UP");
  }

  @GetMapping("/query/keys")
  public Map<String, Object> keys() {
    return queryService.listKeys();
  }

  @GetMapping("/query")
  public Map<String, Object> queryGet(@RequestParam("queryKey") String queryKey) {
    return queryService.run(queryKey);
  }

  @PostMapping("/query")
  public Map<String, Object> queryPost(@RequestBody QueryRequest request) {
    if (request == null || request.getQueryKey() == null) {
      throw new IllegalArgumentException("JSON body must include queryKey");
    }
    return queryService.run(request.getQueryKey());
  }
}
