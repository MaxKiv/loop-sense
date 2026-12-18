use crate::axumstate::AxumState;
use axum::extract::ws::{Message, WebSocket};
use axum::extract::{State, WebSocketUpgrade};
use axum::response::Response;
use futures_util::{sink::SinkExt, stream::StreamExt};
use tokio::time::{self, Duration, MissedTickBehavior};
use tracing::*;

const MEASUREMENT_SEND_PERIOD: Duration = Duration::from_millis(100);

/// Attempt to establish websocket
pub async fn handle_websocket_request(
    ws: WebSocketUpgrade,
    State(state): State<AxumState>,
) -> Response {
    ws.on_upgrade(|socket| handle_ws_measurements(socket, state))
}

/// Continuously send the latest measurements over the websocket.
async fn handle_ws_measurements(socket: WebSocket, state: AxumState) {
    let (mut sender, mut receiver) = socket.split();
    let mut interval = time::interval(MEASUREMENT_SEND_PERIOD);
    interval.set_missed_tick_behavior(MissedTickBehavior::Skip);

    loop {
        tokio::select! {
            _ = interval.tick() => {
                // Get the latest report, if it exists. Keep waiting when no
                // report has been produced yet (e.g. before the MCU connects)
                // instead of closing the websocket.
                let report = {
                    // Lock scope is strictly limited and must not be held across an await.
                    let guard = match state.report.lock() {
                        Ok(g) => g,
                        Err(_) => return,
                    };
                    guard.clone()
                };

                let Some(report) = report else {
                    continue;
                };

                if let Ok(bytes) = serde_json::to_string(&report) {
                    let msg = Message::Text(bytes.into());
                    if let Err(e) = sender.send(msg).await {
                        error!("WebSocket send failed: {}", e);
                        return;
                    }
                }
            }
            message = receiver.next() => {
                match message {
                    Some(Ok(Message::Close(_))) | None => return,
                    Some(Ok(Message::Ping(payload))) => {
                        if let Err(e) = sender.send(Message::Pong(payload)).await {
                            error!("WebSocket pong failed: {}", e);
                            return;
                        }
                    }
                    Some(Err(e)) => {
                        error!("WebSocket receive failed: {}", e);
                        return;
                    }
                    _ => {}
                }
            }
        }
    }
}
