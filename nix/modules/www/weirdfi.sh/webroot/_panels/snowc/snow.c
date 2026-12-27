#include <emscripten.h>
#include <emscripten/html5.h>
#include <emscripten/console.h>
#include <GLES3/gl3.h>
#include <GLES3/gl32.h> // GL_GEOMETRY_SHADER
#include <GLFW/glfw3.h>

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// https://stackoverflow.com/a/6852396
// Assumes 0 <= max <= RAND_MAX
// Returns in the closed interval [0, max]
long randint(long max) {
  unsigned long
    // max <= RAND_MAX < ULONG_MAX, so this is okay.
    num_bins = (unsigned long) max + 1,
    num_rand = (unsigned long) RAND_MAX + 1,
    bin_size = num_rand / num_bins,
    defect   = num_rand % num_bins;

  long x;
  do {
   x = random();
  }
  // This is carefully written not to overflow
  while (num_rand - defect <= (unsigned long)x);

  // Truncated division is intentional
  return x/bin_size;
}

const int MAX_FLAKES = 200;
static int screen_width;
static int screen_height;
static int vscreen_width = 480;
static int vscreen_height = 0; // set based on real window aspect ratio

const float vscreen_quad[] = {
    -1.0f, -1.0f,
    +1.0f, -1.0f,
    -1.0f, +1.0f,
    -1.0f, +1.0f,
    +1.0f, +1.0f,
    +1.0f, -1.0f,
};

typedef struct vec2 {
    float x;
    float y;
} vec2;

typedef struct snowflake_t {
    vec2 position;
} snowflake_t;

static snowflake_t snowflakes[MAX_FLAKES];
static int    n_snowflakes;

double last_tick;

static struct {
    float        vscreen[2];
    unsigned int ticks;
} uniforms_snow;

static struct {
    float        screen[2];
    unsigned int ticks;
} uniforms_screen;

const char *snow_vertex_shader   = @@vert:snow@@;
const char *snow_fragment_shader = @@frag:snow@@;

const char *screen_vertex_shader   = @@vert:screen@@;
const char *screen_fragment_shader = @@frag:screen@@;

static GLuint framebuffer;
static GLuint texture_vscreen;

static GLFWwindow *window;
static GLuint ubo_uniforms_snow, ubo_uniforms_screen;
//vbo_snow layout:
//  2 floats (position)
static GLuint shader_snow, vbo_snow, vao_snow;
static GLuint shader_screen, vbo_quad, vao_quad;

static int ready;

static void console_print(const char *message) {
    char buf[1024];
    buf[0] = '\0';
    strncat(buf, "snow: ", sizeof(buf));
    strncat(buf, message, sizeof(buf));

    emscripten_console_log(buf);
}

static void init_glfw() {
    if (! glfwInit()) {
        fprintf(stderr, "ERROR: could not start GLFW3.\n");
        exit(1);
    }
}

static GLFWwindow* init_window() {
    glfwWindowHint(GLFW_CLIENT_API, GLFW_OPENGL_ES_API);
    glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
    glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 0);
    screen_width  = EM_ASM_INT(return document.documentElement.scrollWidth);
    screen_height = EM_ASM_INT(return document.documentElement.scrollHeight);
    window = glfwCreateWindow(screen_width, screen_height, "Snow", NULL, NULL);
    if (! window) {
        fprintf(stderr, "ERROR: Could not open window with GLFW3.\n");
        glfwTerminate();
        return NULL;
    }
    glfwMakeContextCurrent(window);
    return window;
}

static void destroy_window() {
    glfwDestroyWindow(window);
}

static void init_vscreen_quad() {
    vbo_quad = 0;
    glGenBuffers(1, &vbo_quad);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_quad);
    glBufferData(GL_ARRAY_BUFFER, (2*6) * sizeof(float), vscreen_quad, GL_STATIC_DRAW);

    vao_quad = 0;
    glGenVertexArrays(1, &vao_quad);
    glBindVertexArray(vao_quad);
    glEnableVertexAttribArray(0);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_quad);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, NULL);
}

static void destroy_vscreen_quad() {
    glDeleteVertexArrays(1, &vao_quad);
    vao_quad = 0;

    glDeleteBuffers(1, &vbo_quad);
    vbo_quad = 0;
}

static void create_snow_shader() {
    vbo_snow = 0;
    glGenBuffers(1, &vbo_snow);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_snow);

    vao_snow = 0;
    glGenVertexArrays(1, &vao_snow);
    glBindVertexArray(vao_snow);
    glEnableVertexAttribArray(0);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_snow);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, NULL);

    GLuint vs = glCreateShader(GL_VERTEX_SHADER);
    glShaderSource(vs, 1, &snow_vertex_shader, NULL);
    glCompileShader(vs);
    GLuint fs = glCreateShader(GL_FRAGMENT_SHADER);
    glShaderSource(fs, 1, &snow_fragment_shader, NULL);
    glCompileShader(fs);

    shader_snow = glCreateProgram();
    glAttachShader(shader_snow, fs);
    glAttachShader(shader_snow, vs);
    glLinkProgram(shader_snow);
    glValidateProgram(shader_snow);
}

static void destroy_snow_shader() {
    glDeleteProgram(shader_snow);
    shader_snow = 0;
}

static void create_screen_shader() {
    GLuint vs = glCreateShader(GL_VERTEX_SHADER);
    glShaderSource(vs, 1, &screen_vertex_shader, NULL);
    glCompileShader(vs);
    GLuint fs = glCreateShader(GL_FRAGMENT_SHADER);
    glShaderSource(fs, 1, &screen_fragment_shader, NULL);
    glCompileShader(fs);

    shader_screen = glCreateProgram();
    glAttachShader(shader_screen, fs);
    glAttachShader(shader_screen, vs);
    glLinkProgram(shader_screen);
    glValidateProgram(shader_screen);
}

static void destroy_screen_shader() {
    glDeleteProgram(shader_screen);
    shader_screen = 0;
}

static void init_vscreen() {
    glGenFramebuffers(1, &framebuffer);
    glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);

    glGenTextures(1, &texture_vscreen);
    glBindTexture(GL_TEXTURE_2D, texture_vscreen);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, vscreen_width, vscreen_height, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);

    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);

    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture_vscreen, 0);

    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
        fprintf(stderr, "framebuffer failure");
        glfwTerminate();
    }
}

static void destroy_vscreen() {
    glDeleteTextures(1, &texture_vscreen);
    texture_vscreen = 0;

    glDeleteFramebuffers(1, &framebuffer);
    framebuffer = 0;
}

static void init_uniforms() {
    GLint index, size;
    glUseProgram(shader_snow);

    index = glGetUniformBlockIndex(shader_snow, "GlobalParams_std140");
    if (index == GL_INVALID_INDEX) {
        printf("UBO not found, probably optimized away\n");
        glUseProgram(0);
        return;
    }

    glUniformBlockBinding(shader_snow, index, 0);   

    glGetActiveUniformBlockiv(shader_snow, index, GL_UNIFORM_BLOCK_DATA_SIZE, &size);

    glGenBuffers(1, &ubo_uniforms_snow);
    glBindBuffer(GL_UNIFORM_BUFFER, ubo_uniforms_snow);
    glBufferData(GL_UNIFORM_BUFFER, size, NULL, GL_DYNAMIC_DRAW);

    glBindBufferBase(GL_UNIFORM_BUFFER, 0, ubo_uniforms_snow);

    glUseProgram(shader_screen);

    index = glGetUniformBlockIndex(shader_screen, "GlobalParams_std140");
    if (index == GL_INVALID_INDEX) {
        printf("UBO not found, probably optimized away\n");
        glUseProgram(0);
        return;
    }

    glUniformBlockBinding(shader_screen, index, 1);   
    glGetActiveUniformBlockiv(shader_screen, index, GL_UNIFORM_BLOCK_DATA_SIZE, &size);

    glGenBuffers(1, &ubo_uniforms_screen);
    glBindBuffer(GL_UNIFORM_BUFFER, ubo_uniforms_screen);
    glBufferData(GL_UNIFORM_BUFFER, size, NULL, GL_DYNAMIC_DRAW);

    glBindBufferBase(GL_UNIFORM_BUFFER, 1, ubo_uniforms_screen);

    glUseProgram(0);
}

static void destroy_uniforms() {
    glDeleteBuffers(1, &ubo_uniforms_snow);
    ubo_uniforms_snow = 0;

    glDeleteBuffers(1, &ubo_uniforms_screen);
    ubo_uniforms_screen = 0;
}

static void init_shaders() {
    //TODO: init_vscreen would need to be carefully recalled to support a changing canvas size
    //int x;
    //int y;
    //glfwGetFramebufferSize(window, &x, &y);
    //hmmm
    uniforms_screen.screen[0] = (float)screen_width;
    uniforms_screen.screen[1] = (float)screen_height;
    float aspect = (float)screen_width / (float)screen_height;
    vscreen_height = (int)(((float)vscreen_width) / aspect);

    uniforms_snow.vscreen[0] = vscreen_width;
    uniforms_snow.vscreen[1] = vscreen_height;
    uniforms_snow.ticks = 0;

    snowflake_t f;
    int i = 0;
    for (; i < MAX_FLAKES-1; i++) {
        f.position.x = -75 + randint(vscreen_width+75);
        f.position.y = -75 + randint(vscreen_height+75);
        snowflakes[n_snowflakes++] = f;
    }

    init_vscreen_quad();
    init_vscreen();
    create_snow_shader();
    create_screen_shader();

    init_uniforms();
}

static void destroy_shaders() {
    destroy_uniforms();
    destroy_screen_shader();
    destroy_snow_shader();
    destroy_vscreen();
    destroy_vscreen_quad();
}

static void draw_snow(snowflake_t snow) {
    glUseProgram(shader_snow);
    //upload snow
    glBindBuffer(GL_ARRAY_BUFFER, vbo_snow);
    //generate quads for the snow texture
    int n_floats = 0;
    float floats[MAX_FLAKES * 2 * 6];
    int i = 0;
    float w = 1.0f;
    for (; i < n_snowflakes; i++) {
        float sx = snowflakes[i].position.x;
        float sy = snowflakes[i].position.y;
        floats[n_floats++] = sx - w;
        floats[n_floats++] = sy - w;
        floats[n_floats++] = sx + w;
        floats[n_floats++] = sy - w;
        floats[n_floats++] = sx + w;
        floats[n_floats++] = sy + w;
        floats[n_floats++] = sx + w;
        floats[n_floats++] = sy + w;
        floats[n_floats++] = sx - w;
        floats[n_floats++] = sy + w;
        floats[n_floats++] = sx - w;
        floats[n_floats++] = sy - w;
    }

    glBufferData(GL_ARRAY_BUFFER, n_floats * sizeof(float), floats, GL_DYNAMIC_DRAW);
    //bind framebuffer
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, texture_vscreen);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    GLenum drawBuffers[1] = { GL_COLOR_ATTACHMENT0 };
    glDrawBuffers(1, drawBuffers);
    //upload uniforms
    glBindBuffer(GL_UNIFORM_BUFFER, ubo_uniforms_snow);
    glBufferSubData(GL_UNIFORM_BUFFER, 0, sizeof(uniforms_snow), &uniforms_snow);
    //draw
    //glDrawArrays(GL_TRIANGLE_FAN, 0, 1+N);
    glBindVertexArray(vao_snow);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_snow);
    glEnableVertexAttribArray(0);
    glViewport(0, 0, vscreen_width, vscreen_height);
    glDrawArrays(GL_TRIANGLES, 0, n_snowflakes * 6);
    //cleanup
    glBindBuffer(GL_UNIFORM_BUFFER, 0);
    glBindVertexArray(0);
    glUseProgram(0);
}

static void draw_vscreen() {
    glViewport(0, 0, screen_width, screen_height);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

    glUseProgram(shader_screen);
    //attach tank vertices
    glBindVertexArray(vao_quad);
    //clear
    glClearColor(0,0,0,0);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    //upload uniforms
    glBindBuffer(GL_UNIFORM_BUFFER, ubo_uniforms_screen);
    glBufferSubData(GL_UNIFORM_BUFFER, 0, sizeof(uniforms_screen), &uniforms_screen);
    //draw
    glDrawArrays(GL_TRIANGLES, 0, 6);
    glBindTexture(GL_TEXTURE_2D, 0);
    glUseProgram(0);
    glDisable(GL_BLEND);
}

static void tick() {
    //TODO bind a scroll handle and respond to scrollTop
    uniforms_snow.ticks++;
    uniforms_screen.ticks++;

    int i = 0;
    for (; i < n_snowflakes; i++) {
        snowflakes[i].position.x += sin(((float)uniforms_snow.ticks+i*23)/100.0f)/10.0f;
        if ((snowflakes[i].position.y -= 0.25) < -50)
            snowflakes[i].position.y = vscreen_height + 50;
    }
}

static void render() {
    double now = emscripten_get_now();
    if ((now - last_tick) > (1000.0f/30.0f)) {
        last_tick = now;
        tick();
    }
    tick();

    if (! ready)
        return;

    glfwPollEvents();
    glClearColor(0,0,0,0);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    //draw to vscreen
    for (int i = 0; i < n_snowflakes; i++) {
        draw_snow(snowflakes[i]);
    }
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glViewport(0, 0, uniforms_screen.screen[0], uniforms_screen.screen[1]);
    draw_vscreen();
    glfwSwapBuffers(window);
}

void init() {
    init_window();
    init_shaders();

    ready = 1;
    console_print("ready");
}

void cleanup() {
    ready = 0;

    destroy_shaders();   
    destroy_window();
}

bool resize(
    int type,
    const EmscriptenUiEvent *e,
    void *userdata
) {
    console_print("resize");
    cleanup();
    init();
}

int main(void) {
    init_glfw();
    init();

    emscripten_set_main_loop(render, 0, 1);
    emscripten_set_resize_callback(EMSCRIPTEN_EVENT_TARGET_WINDOW, 0, 1, resize);

    glfwTerminate();
    return 0;
}
