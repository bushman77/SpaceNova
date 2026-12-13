defmodule SpaceNovaWeb.PageController do
  use SpaceNovaWeb, :controller

  def home(conn, _params) do
    render(conn, :home, page_title: "SpaceNova", spacenova_home: true)
  end
end
