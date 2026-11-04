package vn.cirvia.auth.dto;

public class HealthResponse {

    private String status = "UP";
    private String application = "Cirvia";

    public HealthResponse() {
    }

    public HealthResponse(String status, String application) {
        this.status = status;
        this.application = application;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public String getApplication() {
        return application;
    }

    public void setApplication(String application) {
        this.application = application;
    }
}

