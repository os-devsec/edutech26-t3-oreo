"""Módulo de pasarela de pagos: suscripciones (cobro automático), cobros y webhooks."""

from api.pasarela.routers import payments, subscriptions, webhooks

routers = [subscriptions.router, payments.router, webhooks.router]
