output "api-endpoint" {
  value = "http://${aws_instance.web-server.public_ip}/"
}