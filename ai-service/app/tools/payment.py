"""Project authenticated Java payment summaries into safe chat cards."""
import re

from pydantic import ValidationError

from ..clients.booking_api import BookingApiClient, BookingApiError
from ..llm import Message
from .catalog import Clarification
from .schema import BookingPayment, BookingPaymentPreview, PRIVATE_PAYMENT_PREFIX

PAYMENT_ID = re.compile(r"(?<!\w)#\s*(\d+)(?!\w)|\bđơn(?:\s+số)?\s+(\d+)(?!\w)", re.IGNORECASE)


def booking_payment(api: BookingApiClient, call: BookingPayment, token: str,
                    message: str, history: list[Message]) -> tuple[str, BookingPaymentPreview]:
    booking_id = call.booking_id
    recent_ids = {one or two for turn in history for one, two in PAYMENT_ID.findall(turn.content)}
    mentioned_now = booking_id is not None and re.search(rf"(?<!\w){booking_id}(?!\w)", message)
    if booking_id is None or not (mentioned_now or str(booking_id) in recent_ids):
        raise Clarification("Bạn muốn xem thanh toán cho đơn số mấy? "
                            "Bạn có thể hỏi “Xem lịch đặt của tôi” để tìm mã đơn.")
    try:
        data = api.booking_payment(booking_id, token)
    except BookingApiError as exc:
        if exc.status_code == 404:
            raise Clarification("Mình chưa tìm thấy mã này trong lịch đặt của bạn.") from exc
        raise

    try:
        payment = BookingPaymentPreview(
            booking_id=data["bookingId"], booking_date=data["bookingDate"], amount=data["amount"],
            status=data["status"], momo_available=data["momoAvailable"],
        )
    except (KeyError, TypeError, ValidationError) as exc:
        raise BookingApiError("Unexpected booking payment response") from exc
    if payment.booking_id != booking_id:
        raise BookingApiError("Unexpected booking ID in payment response")

    status = {
        "PAID": "MoMo đã xác nhận thanh toán.",
        "PENDING": "Giao dịch đang chờ MoMo xác nhận.",
        "FAILED": "Lần thanh toán trước chưa thành công.",
        "UNPAID": "Đơn chưa có thanh toán MoMo.",
    }[payment.status]
    if payment.momo_available and payment.status != "PAID":
        status += " Bạn có thể mở MoMo từ thẻ bên dưới."
    return f"{PRIVATE_PAYMENT_PREFIX} {status}", payment
