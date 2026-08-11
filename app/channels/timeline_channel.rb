class TimelineChannel < ApplicationCable::Channel
  def subscribed
    stream_from "timeline"
  end

  def unsubscribed
  end
end
