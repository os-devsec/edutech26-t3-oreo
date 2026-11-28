from fastapi import APIRouter, Depends
from psycopg2.extensions import connection

from shared.db import get_db
from shared.security import verify_webhook_signature
from api.pasarela.schemas import PaymentWebhookIn, WebhookAck
from api.pasarela.services import pagos as service

router = APIRouter(prefix="/webhooks", tags=["webhooks"])


@router.post("/payment", response_model=WebhookAck, dependencies=[Depends(verify_webhook_signature)])
def webhook_pago(evento: PaymentWebhookIn, conn: connection = Depends(get_db)):
    """Recibe la confirmación de la pasarela y actualiza el estado del pago.

    El trigger de la base sincroniza la pensión. Eventos repetidos se aceptan sin cambios.
    """
    return service.procesar_webhook(conn, evento)
