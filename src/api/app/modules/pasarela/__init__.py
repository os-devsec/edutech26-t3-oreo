"""Módulo de pasarela de pagos: suscripciones (cobro automático), cobros y webhooks."""

from app.modules.pasarela.routers import payments, subscriptions, webhooks

routers = [subscriptions.router, payments.router, webhooks.router]
