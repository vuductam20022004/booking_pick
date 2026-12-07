"""Dung do thi LangGraph.

Moi luot chon mot nhanh. Nhanh tools thuc thi mot cong cu da kiem schema.

    START -> router -> {faq | advisory | booking | tools} -> END
"""
from __future__ import annotations

from datetime import datetime

from langgraph.graph import END, START, StateGraph

from ..clients.booking_api import BookingApiClient
from ..config import Settings, settings as default_settings
from ..llm import LLMProvider, build_llm
from ..retrieval import get_store
from ..tools.weather import ForecastClient
from ..vectorstore import VectorStore
from .nodes import make_advisory, make_booking, make_faq, make_router, make_tools
from .state import AgentState


def build_agent(
    *,
    llm: LLMProvider | None = None,
    store: VectorStore | None = None,
    api: BookingApiClient | None = None,
    forecast: ForecastClient | None = None,
    settings: Settings | None = None,
    now=datetime.now,
):
    """Tra ve do thi da bien dich. Moi phu thuoc deu tiem duoc de kiem thu."""
    settings = settings or default_settings
    llm = llm or build_llm(settings)
    store = store or get_store(settings)
    api = api or BookingApiClient(settings.booking_api_base_url)
    forecast = forecast or ForecastClient(settings.weatherapi_key)

    graph = StateGraph(AgentState)
    graph.add_node("router", make_router(llm))
    graph.add_node("faq", make_faq(llm, store))
    graph.add_node("advisory", make_advisory(llm, store, api))
    graph.add_node("booking", make_booking(llm, store, api, forecast, now=now))
    graph.add_node("tools", make_tools(llm, api, forecast, now=now))

    graph.add_edge(START, "router")
    branches = ("faq", "advisory", "booking", "tools")
    graph.add_conditional_edges(
        "router",
        lambda state: state["intent"],
        {branch: branch for branch in branches},
    )
    for branch in branches:
        graph.add_edge(branch, END)

    return graph.compile()
