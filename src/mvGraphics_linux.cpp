#include "mvGraphics.h"

#include "mvLinuxSpecifics.h"

#include "mvViewport.h"
#include "mvProfiler.h"
#include "mvCallbackRegistry.h"

#include "imgui_impl_glfw.h"
#include "imgui_impl_opengl3.h"

mvGraphics
setup_graphics(mvViewport& viewport)
{
    mvGraphics graphics{};
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;
    const char* glsl_version = "#version 130";
    ImGui_ImplOpenGL3_Init(glsl_version);
    return graphics;
}

void
resize_swapchain(mvGraphics& graphics, int width, int height)
{

}

void
cleanup_graphics(mvGraphics& graphics)
{

}

static void
capture_frame_buffer(int display_w, int display_h)
{
    int img_size = display_w * display_h * 4;

    std::vector<uint8_t> pixels(img_size);
    glReadPixels(0, 0, display_w, display_h, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());

    // Flip vertically (image from OpenGL is bottom-up)
    int row_bytes = display_w * 4;
    std::vector<uint8_t> flipped(img_size);
    const uint8_t* src = &pixels[0];
    uint8_t* dst = &flipped[img_size - row_bytes];
    for (int row = 0; row < display_h; ++row, src += row_bytes, dst -= row_bytes)
        memcpy(dst, src, row_bytes);

    mvFrameBitmap bmp;
    bmp.data = &flipped[0];
    bmp.width = display_w;
    bmp.height = display_h;
    bmp.stride = row_bytes;

    mvRunFrameBufTasks(bmp);
}

void
present(mvGraphics& graphics, mvColor& clearColor, bool vsync)
{
    MV_PROFILE_SCOPE("Presentation")

    mvViewport* viewport = GContext->viewport;
    auto viewportData = (mvViewportData*)viewport->platformSpecifics;

    glfwGetWindowPos(viewportData->handle, &viewport->xpos, &viewport->ypos);

    glfwSwapInterval(viewport->vsync ? 1 : 0); // Enable vsync

    // Rendering
    ImGui::Render();
    int display_w, display_h;
    glfwGetFramebufferSize(viewportData->handle, &display_w, &display_h);

    glViewport(0, 0, display_w, display_h);
    glClearColor(viewport->clearColor.r, viewport->clearColor.g, viewport->clearColor.b, viewport->clearColor.a);
    glClear(GL_COLOR_BUFFER_BIT);
    ImGui_ImplOpenGL3_RenderDrawData(ImGui::GetDrawData());

    // Frame capture for output_frame_buffer
    if (!GContext->callbackRegistry->frameBufTasks.empty())
    {
        capture_frame_buffer(display_w, display_h);
    }

    glfwSwapBuffers(viewportData->handle);
}