provider "kubernetes" {
  config_path    = var.kubeconfig_path
  config_context = var.kube_context
}

module "web_app" {
  source       = "../modules/web-app"
  name         = var.name
  secret_value = var.secret_value
}